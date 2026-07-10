import ucie_pkg::*; 

module cxl_protocol_engine  

#(
    parameter FLIT_WIDTH = 256,
    parameter MAX_OUTSTANDING_TLPs = 32
)
(
    input logic                     engine_enable,
    input logic                     clk,    
    input logic                     rst_n, 

    // FDI Interface
    input logic [FLIT_WIDTH-1:0]    fdi_rx_pld,
    input ucie_flit_header_pack     fdi_rx_header,
    input logic                     fdi_rx_valid,
    output logic                    fdi_rx_done, 

    output logic [FLIT_WIDTH-1:0]   fdi_tx_pld,
    output ucie_flit_header_pack    fdi_tx_header,
    output logic                    fdi_tx_done,
    input logic                     fdi_tx_valid, 

    // CXL.io (PCIe)
    input logic [255:0]             cxl_io_rx_pld, 
    input pcie_tlp_header_pack      cxl_io_rx_header,
    input logic                     cxl_io_rx_valid,
    output logic                    cxl_io_rx_done,

    output logic [255:0]            cxl_io_tx_pld,
    output pcie_tlp_header_pack     cxl_io_tx_header,
    output logic                    cxl_io_tx_done,
    input logic                     cxl_io_tx_valid,

    // CXL.cache
    input logic [511:0]             cxl_cache_rx_pld,
    input cxl_cache_header_pack     cxl_cache_rx_header,
    input logic                     cxl_cache_rx_valid,
    output logic                    cxl_cache_rx_done,

    output logic [511:0]            cxl_cache_tx_pld,
    output cxl_cache_header_pack    cxl_cache_tx_header,
    output logic                    cxl_cache_tx_done,
    input logic                     cxl_cache_tx_valid,

    // CXL.mem     
    input logic [511:0]             cxl_mem_rx_pld,
    input cxl_mem_header_pack       cxl_mem_rx_header,
    input logic                     cxl_mem_rx_valid,
    output logic                    cxl_mem_rx_done,

    output logic [511:0]            cxl_mem_tx_pld,
    output cxl_mem_header_pack      cxl_mem_tx_header,
    output logic                    cxl_mem_tx_done,
    input logic                     cxl_mem_tx_valid
);

    // =========================================================================
    //  Internal Structures & States
    // =========================================================================

    typedef enum logic [1:0] {
        TX_IDLE         = 2'b00,
        TX_SEND_IO      = 2'b01,
        TX_SEND_CACHE   = 2'b10,
        TX_SEND_MEM     = 2'b11
    } e_TX_STATE;

    typedef enum logic [1:0] {
        RX_IDLE         = 2'b00,
        RX_ACC_IO       = 2'b11,
        RX_ACC_CACHE    = 2'b01, // Accumulate Cache (Wait for 2nd flit)
        RX_ACC_MEM      = 2'b10  // Accumulate Mem
    } e_RX_STATE;

    pcie_tlp_pack   cxl_io_fifo_out;
    cxl_cache_pack  cxl_cache_fifo_out;
    cxl_mem_pack    cxl_mem_fifo_out;
    logic           cxl_io_pop, cxl_cache_pop, cxl_mem_pop;
    logic           cxl_io_empty, cxl_cache_empty, cxl_mem_empty;
    logic           cxl_io_full, cxl_cache_full, cxl_mem_full;
    logic [7:0]     tx_rr_cnt;
    logic [1023:0]  tx_shifter;
    logic [15:0]    tx_flit_cnt, tx_current_idx;
    logic           io_conversion_ena;//pcie/IO conversion enable sign
    ucie_flit_pack  flit_rx_reg;

    ucie_flit_pack  converted_cxl_io;
    pcie_tlp_pack   converted_tlp;
    e_TX_STATE      tx_state;

    e_RX_STATE      rx_state;
    logic [255:0]   rx_temp_buffer;
    logic [255:0]   rx_second_buffer;
    logic           rx_second_flit_ready;
    ucie_flit_header_pack rx_temp_header;

    //=========================================================================
    // TX PATH (CXL -> FDI) - Arbitration & Fragmentation
    //=========================================================================
    
    // --- TX FIFOs ---
    bram2FIFO #(.B($bits(pcie_tlp_pack)), .W(3)) tx_fifo_io (
        .wr_clk(clk), .rd_clk(clk),
        .wrrst_n(rst_n), .rdrst_n(rst_n),
        .wr(cxl_io_rx_valid), .rd(cxl_io_pop),
        .w_data({cxl_io_rx_pld, cxl_io_rx_header, 1'b0, cxl_io_rx_valid}),
        .empty(cxl_io_empty), .r_data(cxl_io_fifo_out),
        .full(cxl_io_full)
    );

    bram2FIFO #(.B($bits(cxl_cache_pack)), .W(3)) tx_fifo_cache (
        .wr_clk(clk), .rd_clk(clk),
        .wrrst_n(rst_n), .rdrst_n(rst_n),
        .wr(cxl_cache_rx_valid), .rd(cxl_cache_pop),
        .w_data({cxl_cache_rx_pld, cxl_cache_rx_header, cxl_cache_rx_valid}),
        .empty(cxl_cache_empty), .r_data(cxl_cache_fifo_out),
        .full(cxl_cache_full)
    );

    bram2FIFO #(.B($bits(cxl_mem_pack)), .W(3)) tx_fifo_mem (
        .wr_clk(clk), .rd_clk(clk),
        .wrrst_n(rst_n), .rdrst_n(rst_n),
        .wr(cxl_mem_rx_valid), .rd(cxl_mem_pop),
        .w_data({cxl_mem_rx_pld, cxl_mem_rx_header, cxl_mem_rx_valid}),
        .empty(cxl_mem_empty), .r_data(cxl_mem_fifo_out),
        .full(cxl_mem_full)
    );

    assign cxl_io_rx_done = !cxl_io_full;
    assign cxl_cache_rx_done = !cxl_cache_full;
    assign cxl_mem_rx_done = !cxl_mem_full;

    pcie_conversion #(
        .FLIT_WIDTH(FLIT_WIDTH), .MAX_OUTSTANDING_TLPs(MAX_OUTSTANDING_TLPs)
    )   PCIe_conversion_instan(
        .clk           (clk), .rst_n         (rst_n), .converted_flit           (converted_cxl_io), .engine_enable           (io_conversion_ena&&engine_enable),
        .converted_tlp (converted_tlp), .raw_flit      (flit_rx_reg), .raw_tlp       (cxl_io_fifo_out)
    );

    // --- TX State Machine ---
    always_ff @(posedge clk) begin
        if (!rst_n) begin
            tx_state <= TX_IDLE;
            tx_rr_cnt <= 0;
            fdi_tx_done <= 0;
            cxl_io_pop <= 0; 
            cxl_cache_pop <= 0; 
            cxl_mem_pop <= 0;
            tx_current_idx <= 0;
            io_conversion_ena <= 0;
            tx_shifter <= 0;
            fdi_tx_pld <= 0;
            fdi_tx_header <= 0;
        end else if (engine_enable) begin
                // Defaults
                cxl_io_pop <= 0; 
                cxl_cache_pop <= 0; 
                cxl_mem_pop <= 0;
                fdi_tx_done <= 0; 
                case (tx_state)
                    TX_IDLE: begin
                        tx_current_idx <= 0;
                        tx_rr_cnt <= tx_rr_cnt + 1;
                                case (tx_rr_cnt[1:0])
                                    2'b00   : begin
                                            if (!cxl_io_empty) begin
                                                tx_state <= TX_SEND_IO;
                                                io_conversion_ena <= 1'b1;
                                                tx_shifter <= cxl_io_fifo_out.data;
                                            end else if (!cxl_mem_empty) begin
                                                tx_state <= TX_SEND_MEM;
                                                tx_shifter <= cxl_mem_fifo_out.data;
                                            end else if (!cxl_cache_empty) begin
                                                tx_state <= TX_SEND_CACHE;
                                                tx_shifter <= cxl_cache_fifo_out.data;
                                            end
                                    end
                                    2'b01   : begin
                                            if (!cxl_mem_empty) begin
                                                tx_state <= TX_SEND_MEM;
                                                tx_shifter <= cxl_mem_fifo_out.data;
                                            end else if (!cxl_cache_empty) begin
                                                tx_state <= TX_SEND_CACHE;
                                                tx_shifter <= cxl_cache_fifo_out.data;
                                            end else if (!cxl_io_empty) begin
                                                tx_state <= TX_SEND_IO;
                                                tx_shifter <= cxl_io_fifo_out.data;
                                                io_conversion_ena <= 1'b1;
                                            end
                                    end
                                    2'b10   : begin
                                            if (!cxl_cache_empty) begin
                                                tx_state <= TX_SEND_CACHE;
                                                tx_shifter <= cxl_cache_fifo_out.data;
                                            end else if (!cxl_io_empty) begin
                                                tx_state <= TX_SEND_IO;
                                                tx_shifter <= cxl_io_fifo_out.data;
                                                io_conversion_ena <= 1'b1;
                                            end else if (!cxl_mem_empty) begin
                                                tx_state <= TX_SEND_MEM;
                                                tx_shifter <= cxl_mem_fifo_out.data;
                                            end
                                    end
                                    default : begin
                                            if (!cxl_io_empty) begin
                                                tx_state <= TX_SEND_IO;
                                                tx_shifter <= cxl_io_fifo_out.data;
                                                io_conversion_ena <= 1'b1;
                                            end else if (!cxl_mem_empty) begin
                                                tx_state <= TX_SEND_MEM;
                                                tx_shifter <= cxl_mem_fifo_out.data;
                                            end else if (!cxl_cache_empty) begin
                                                tx_state <= TX_SEND_CACHE;
                                                tx_shifter <= cxl_cache_fifo_out.data;
                                            end
                                    end
                                endcase
                    end

                    TX_SEND_IO: begin
                        fdi_tx_done <= 1;
                        fdi_tx_pld <= converted_cxl_io.data;
                        fdi_tx_header <= converted_cxl_io.header;
                        if (fdi_tx_valid) begin
                            cxl_io_pop <= 1;
                            tx_state <= TX_IDLE;
                        end
                    end

                    TX_SEND_CACHE: begin
                        fdi_tx_done <= 1;
                        fdi_tx_header <= cxl_cache_fifo_out.header;
                        //fdi_tx_header.protocol_id <= PROTOCOL_CXL_CACHE;
                        if (tx_current_idx == 0) begin
                            fdi_tx_pld <= tx_shifter[255:0];
                            if (fdi_tx_valid) begin 
                                tx_current_idx <= 1;
                            end
                        end else begin
                            fdi_tx_pld <= tx_shifter[511:256];
                            if (fdi_tx_valid) begin
                                cxl_cache_pop <= 1;
                                tx_state <= TX_IDLE;
                            end
                        end
                    end

                    TX_SEND_MEM: begin
                        // Similar to CACHE (2 cycles for 512 bits)
                        fdi_tx_done <= 1;
                        fdi_tx_header <= cxl_mem_fifo_out.header;
                        if (tx_current_idx == 0) begin
                            fdi_tx_pld <= tx_shifter[255:0];
                            if (fdi_tx_valid) tx_current_idx <= 1;
                        end else begin
                            fdi_tx_pld <= tx_shifter[511:256];
                            if (fdi_tx_valid) begin
                                cxl_mem_pop <= 1;
                                tx_state <= TX_IDLE;
                            end
                        end
                    end
                endcase
        end
    end

    //=========================================================================
    // RX PATH (FDI -> CXL) - Demux & Reassembly
    //=========================================================================

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            rx_state <= RX_IDLE;
            fdi_rx_done <= 0;
            cxl_io_tx_done <= 0;
            cxl_cache_tx_done <= 0;
            cxl_mem_tx_done <= 0;
            rx_temp_buffer <= 0;
            rx_second_buffer <= 0;
            rx_second_flit_ready <= 1'b0;
            rx_temp_header <= 0;
            flit_rx_reg <= 0;
            cxl_io_tx_pld <= 0;
            cxl_io_tx_header <= 0;
            cxl_cache_tx_pld <= 0;
            cxl_cache_tx_header <= 0;
            cxl_mem_tx_pld <= 0;
            cxl_mem_tx_header <= 0;
        end else if (engine_enable) begin
                cxl_io_tx_done <= 0;
                cxl_cache_tx_done <= 0;
                cxl_mem_tx_done <= 0;
                fdi_rx_done <= 1'b0; 

                case (rx_state)
                    RX_IDLE: begin
                        fdi_rx_done <= 1'b1;
                        rx_second_flit_ready <= 1'b0;
                        if (fdi_rx_valid) begin
                            case (fdi_rx_header.protocol_id)
                                PROTOCOL_CXL_IO: begin
                                    flit_rx_reg.data <= fdi_rx_pld;
                                    flit_rx_reg.header <= fdi_rx_header;
                                    rx_state <= RX_ACC_IO;
                                end
                                PROTOCOL_CXL_CACHE: begin
                                    rx_temp_buffer <= fdi_rx_pld;
                                    rx_temp_header <= fdi_rx_header; 
                                    rx_state <= RX_ACC_CACHE;
                                end

                                PROTOCOL_CXL_MEM: begin
                                    rx_temp_buffer <= fdi_rx_pld;
                                    rx_temp_header <= fdi_rx_header;
                                    rx_state <= RX_ACC_MEM;
                                end
                                
                                default: begin
                                end
                            endcase
                        end
                    end
                    RX_ACC_IO: begin
                        cxl_io_tx_pld <= converted_tlp.data;
                        cxl_io_tx_header <= converted_tlp.header;
                        cxl_io_tx_done <= 1'b1;
                        if (cxl_io_tx_valid) begin
                            rx_state <= RX_IDLE;
                        end
                    end

                    RX_ACC_CACHE: begin
                        if (!rx_second_flit_ready) begin
                            fdi_rx_done <= 1'b1;
                            if (fdi_rx_valid) begin
                                rx_second_buffer <= fdi_rx_pld;
                                rx_second_flit_ready <= 1'b1;
                            end
                        end else begin
                            cxl_cache_tx_pld <= {rx_second_buffer, rx_temp_buffer};
                            cxl_cache_tx_header <= rx_temp_header;
                            cxl_cache_tx_done <= 1'b1;
                            if (cxl_cache_tx_valid) begin
                                rx_state <= RX_IDLE;
                                rx_second_flit_ready <= 1'b0;
                            end
                        end
                    end

                    RX_ACC_MEM: begin
                        if (!rx_second_flit_ready) begin
                            fdi_rx_done <= 1'b1;
                            if (fdi_rx_valid) begin
                                rx_second_buffer <= fdi_rx_pld;
                                rx_second_flit_ready <= 1'b1;
                            end
                        end else begin
                            cxl_mem_tx_pld <= {rx_second_buffer, rx_temp_buffer};
                            cxl_mem_tx_header <= rx_temp_header;
                            cxl_mem_tx_done <= 1'b1;
                            if (cxl_mem_tx_valid) begin
                                rx_state <= RX_IDLE;
                                rx_second_flit_ready <= 1'b0;
                            end
                        end
                    end
                endcase
        end
    end

endmodule
module pcie_protocol_engine
import ucie_pkg::*;
#( 
    parameter FLIT_WIDTH = 256,
    parameter MAX_OUTSTANDING_TLPs = 6
)
(
    // config
    input logic                 engine_enable,
    // clk and rst
    input logic                 clk,
    input logic                 rst_n,
    
    // pcie TLP interface
    input logic [255:0]         tlp_rx_pld,
    input pcie_tlp_header_pack  tlp_rx_header,
    input logic                 tlp_rx_valid,
    output logic                tlp_rx_done,
    output logic                tlp_tx_eop, //end of packet
    
    output logic [255:0]        tlp_tx_pld,
    output pcie_tlp_header_pack tlp_tx_header,
    input  logic                tlp_tx_valid,
    output logic                tlp_tx_done,
    
    // UCIe FLIT interface
    output ucie_flit_header_pack fdi_tx_header,
    output logic [FLIT_WIDTH-1:0] fdi_tx_pld,
    input logic                  fdi_tx_valid,
    output logic                 fdi_tx_done,
    
    input ucie_flit_header_pack  fdi_rx_header,
    input logic [FLIT_WIDTH-1:0] fdi_rx_pld,
    output logic                 fdi_rx_done,
    input logic                  fdi_rx_valid
);

    
    logic           rx_tlp_fifo_full, rx_tlp_fifo_empty;
    logic           rx_flit_fifo_full, rx_flit_fifo_empty;
    logic [31:0]    clk_cnt;
    
    pcie_tlp_pack   tlp_reg_in, tlp_reg_out, current_tlp;
    pcie_tlp_pack   converted_tlp; 
    ucie_flit_pack  flit_reg_in, flit_reg_out, current_flit;
    ucie_flit_pack  converted_flit; 
    
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            clk_cnt <= 0;
        end else begin
            clk_cnt <= clk_cnt + 1;
        end
    end
    
    always_comb begin
        tlp_reg_in = '{
                    data: tlp_rx_pld,
                    header: tlp_rx_header,
                    valid: tlp_rx_valid,
                    done: 1'b0,
                    timestamp: clk_cnt
                    };
        flit_reg_in = '{
                    data: fdi_rx_pld,
                    header: fdi_rx_header,
                    timestamp: clk_cnt,
                    valid: fdi_rx_valid,
                    done: 1'b0
        };
         // 简单的流控逻辑
        tlp_rx_done = !rx_tlp_fifo_full;
        fdi_rx_done = !rx_flit_fifo_full;
    end
    
    localparam int FIFO_W = $bits(pcie_tlp_pack);
    
    //======================================================
    // FIFO instantialize
    //======================================================
    FIFO #( .B(FIFO_W), .W(8) ) FIFO_inst1 (
        .clk(clk), .rst_n(rst_n),
        .wr(tlp_rx_valid),
        .rd(engine_enable && !rx_tlp_fifo_empty), 
        .w_data(tlp_reg_in),
        .full(rx_tlp_fifo_full),
        .empty(rx_tlp_fifo_empty),
        .r_data(tlp_reg_out)
    );
    
    FIFO #( .B($bits(ucie_flit_pack)), .W(8) ) FIFO_inst2 (
        .clk(clk), .rst_n(rst_n),
        .wr(fdi_rx_valid),
        .rd(engine_enable && !rx_flit_fifo_empty),
        .w_data(flit_reg_in),
        .full(rx_flit_fifo_full),
        .empty(rx_flit_fifo_empty),
        .r_data(flit_reg_out)
    );

    //=======================================================
    //Functionality initialized
    //=======================================================
    pcie_conversion #(
        .FLIT_WIDTH(FLIT_WIDTH), .MAX_OUTSTANDING_TLPs(MAX_OUTSTANDING_TLPs)
    )   PCIe_conversion_instan(
        .clk           (clk), .rst_n         (rst_n), .converted_flit(converted_flit),.engine_enable    (engine_enable),
        .converted_tlp (converted_tlp), .raw_flit      (flit_reg_out), .raw_tlp       (tlp_reg_out), .converted_tlp_eop(tlp_tx_eop)
    );

    
    // =============================================================
    // FDI Transmission
    // =============================================================
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            fdi_tx_done <= 1'b0;
            fdi_tx_header <= '0;
            fdi_tx_pld <= '0;
        end else if (engine_enable) begin
            if (converted_flit.done && !rx_tlp_fifo_empty) begin
                fdi_tx_header <= converted_flit.header;
                fdi_tx_pld <= converted_flit.data;
                fdi_tx_done <= 1'b1;
            end else begin
                fdi_tx_done <= 1'b0;
            end
        end
    end
    
    // =============================================================
    // TLP Transmission
    // =============================================================
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            tlp_tx_done <= 1'b0;
            tlp_tx_header <= '0;
            tlp_tx_pld <= '0;
        end else if (engine_enable) begin
            if (converted_tlp.done && !rx_flit_fifo_empty) begin
                tlp_tx_header <= converted_tlp.header;
                tlp_tx_pld <= converted_tlp.data;
                tlp_tx_done <= 1'b1;
            end else begin
                tlp_tx_done <= 1'b0;
            end
        end
    end

endmodule


	
	
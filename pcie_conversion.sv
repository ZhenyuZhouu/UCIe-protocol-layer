module pcie_conversion 
import ucie_pkg::*; 
#(
    parameter FLIT_WIDTH = 256,
    parameter MAX_OUTSTANDING_TLPs = 6
)
(
	input 					clk,    // Clock
	input 					rst_n,  // Asynchronous reset active low
	input					engine_enable,
	input ucie_flit_pack	raw_flit,
	input pcie_tlp_pack		raw_tlp,
	output ucie_flit_pack  	converted_flit,
	output pcie_tlp_pack	converted_tlp,
    output logic            converted_tlp_eop
);
	typedef struct packed {
        logic                  valid;
        logic[15:0]            tag;
        logic[31:0]            timestamp;
    } outstanding_tlps_pack;
    
	outstanding_tlps_pack outstanding_tlps[MAX_OUTSTANDING_TLPs-1:0] = '{default: '0}; 

	logic           rx_tlp_fifo_full, rx_tlp_fifo_empty;
    logic           rx_flit_fifo_full, rx_flit_fifo_empty;
    logic [31:0]    clk_cnt;
    
    logic [5:0]     outstanding_cnt, outstanding_ptr;
    logic           req_add_outstanding;
    outstanding_tlps_pack req_add_data;
    logic           req_remove_outstanding;
    logic [15:0]    req_remove_tag;

    logic [15:0]    total_byte, total_flit, flit_idx;



	//-------------------------------------------------------------
    // combinatorial
    //-------------------------------------------------------------
    always_comb begin
        total_byte = (raw_tlp.header.typ == TLP_MEM_READ_64 || 
                    raw_tlp.header.typ == TLP_MEM_WRITE_64) ? (raw_tlp.header.length*4 +16) : 
                    (raw_tlp.header.length*4 +12);
        
        total_flit = (total_byte+(FLIT_WIDTH/8)-1)/(FLIT_WIDTH/8);
    end
    
    // always_ff @(posedge clk or negedge rst_n) begin
    //     if (!rst_n) begin
    //         clk_cnt <= 0;
    //     end else begin
    //         clk_cnt <= clk_cnt + 1;
    //     end
    // end
    
    // always_comb begin
    //     tlp_reg_in = '{
    //                 data: tlp_rx_pld,
    //                 header: tlp_rx_header,
    //                 valid: 1'b1,
    //                 timestamp: clk_cnt
    //                 };
    //     flit_reg_in = '{
    //                 data: fdi_rx_pld,
    //                 header: fdi_rx_header,
    //                 timestamp: clk_cnt,
    //                 valid: 1'b1
    //     };

    //     tlp_rx_done = !rx_tlp_fifo_full;
    //     fdi_rx_done = !rx_flit_fifo_full;
    // end
    
    localparam int FIFO_W = $bits(pcie_tlp_pack);


    //=============================================================
    // PCIe TLP to UCIe FLIT conversion
    //=============================================================
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            flit_idx <= '0;
            req_add_outstanding <= 1'b0;
            req_add_data <= '0;
            converted_flit <= '0;
        end else if (engine_enable) begin
            req_add_outstanding <= 1'b0;
                if (total_flit == 1) begin
                    converted_flit.header.typ <= TLP_START_ONLY;
                end else begin
                    if (flit_idx == 0) begin
                        converted_flit.header.typ <= TLP_START;
                    end else if (flit_idx == total_flit-1) begin
                        converted_flit.header.typ <= TLP_END;
                    end else begin
                        converted_flit.header.typ <= TLP_FRAGMENT;
                    end
                end
                
                if (flit_idx >= total_flit - 1) begin
                    flit_idx <= 0;
                end else begin
                    flit_idx <= flit_idx + 1;
                end
                
                converted_flit.header.protocol_id <= PROTOCOL_PCIE; 
                converted_flit.header.fmt <= FLIT_68B_STD;
                converted_flit.data <= raw_tlp.data; 
                converted_flit.done <= 1'b1;
                converted_flit.timestamp <= raw_tlp.timestamp;
                
            end else begin
                converted_flit.done <= 1'b0;
        end
    end
    
    // =============================================================
    // Flit to TLP conversion
    // =============================================================
    typedef enum logic {
        RX_IDLE,
        RX_PAYLOAD
    } rx_state_t;

    rx_state_t          rx_state;
    logic [15:0]        total_tlp;
    logic [15:0]        remain_tlp;

    always_comb begin
        if (raw_flit.header.typ == TLP_MEM_WRITE_64) begin
            total_tlp = ((raw_flit.header.length*4)+16)/32;
    end else begin
           total_tlp = ((raw_flit.header.length*4)+12)/32; 
       end
    end


    always_ff @(posedge clk or negedge rst_n) begin
        if(~rst_n) begin
            req_remove_outstanding <= 1'b0;
            req_remove_tag <= '0;
            converted_tlp <= '0;
            converted_tlp_eop <= '0;
            rx_state <= RX_IDLE;
            remain_tlp <= 0;
        end else if (engine_enable) begin
            req_remove_outstanding <= 1'b0;
            converted_tlp.done <= 1'b0;
            converted_tlp_eop <= 1'b0;
            converted_tlp.timestamp <= raw_flit.timestamp;
                if (rx_state == RX_IDLE) begin
                    converted_tlp.header.length <= raw_flit.data[97:88];
                    converted_tlp.header.typ <= tlp_typ_pack'(raw_flit.data[87:83]);
                    converted_tlp.header.tag <= raw_flit.data[102:98];
                    if (total_tlp <= 1) begin
                        converted_tlp_eop <= 1'b1;
                        rx_state <= RX_IDLE;
                        converted_tlp.data <= raw_flit.data;
                        converted_tlp.done <= 1'b1;
                    end else begin
                        remain_tlp <= total_tlp;
                        converted_tlp_eop <= 1'b0;
                        rx_state <= RX_PAYLOAD;
                        converted_tlp.data <= raw_flit.data;
                        converted_tlp.done <= 1'b1;
                    end
                end else begin
                    converted_tlp.header <= converted_tlp.header;
                    remain_tlp <= remain_tlp - 1;
                    if (remain_tlp == 0) begin
                        converted_tlp_eop <= 1'b1;
                        rx_state <= RX_IDLE;
                    end else begin
                        converted_tlp_eop <= 1'b0;
                        rx_state <= RX_PAYLOAD;
                    end
                end
        end
    end
    
endmodule : pcie_conversion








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


    
    // typedef struct packed {
    //     logic                  valid;
    //     logic[15:0]            tag;
    //     logic[31:0]            timestamp;
    // } outstanding_tlps_pack;
    
    // logic           rx_tlp_fifo_full, rx_tlp_fifo_empty;
    // logic           rx_flit_fifo_full, rx_flit_fifo_empty;
    // logic [31:0]    clk_cnt;
    
    // logic [5:0]     outstanding_cnt, outstanding_ptr;
    // logic           req_add_outstanding;
    // outstanding_tlps_pack req_add_data;
    // logic           req_remove_outstanding;
    // logic [15:0]    req_remove_tag;

    // logic [$clog2(4096):0] base_idx;
    // logic [15:0]    total_byte, total_flit, flit_idx;
    
    pcie_tlp_pack   tlp_reg_in, tlp_reg_out, current_tlp;
    pcie_tlp_pack   converted_tlp; 
    ucie_flit_pack  flit_reg_in, flit_reg_out, current_flit;
    ucie_flit_pack  converted_flit; 
    
    // outstanding_tlps_pack outstanding_tlps[MAX_OUTSTANDING_TLPs-1:0] = '{default: '0};
    
    // //-------------------------------------------------------------
    // // combinatorial
    // //-------------------------------------------------------------
    // always_comb begin
    //     total_byte = (current_tlp.header.typ == TLP_MEM_READ_64 || 
    //                 current_tlp.header.typ == TLP_MEM_WRITE_64) ? (current_tlp.header.length*4 +16) : 
    //                 (current_tlp.header.length*4 +12);
        
    //     // 防止除以 0 风险，虽然这里 FLIT_WIDTH 是常数
    //     total_flit = (total_byte+(FLIT_WIDTH/8)-1)/(FLIT_WIDTH/8);
    //     base_idx = flit_idx*FLIT_WIDTH; // 注意：Verilog slice 是 [base +: width] 或 [base -: width]
    // end
    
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
    //     // 简单的流控逻辑
        tlp_rx_done = !rx_tlp_fifo_full;
        fdi_rx_done = !rx_flit_fifo_full;
    // end
    
    // localparam int FIFO_W = $bits(pcie_tlp_pack);
    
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

   //  //=============================================================
   //  // Outstanding TLP
   //  //=============================================================
   //  always_ff @(posedge clk or negedge rst_n) begin
   //      if (!rst_n) begin
   //          outstanding_cnt <= '0;
   //          outstanding_ptr <= '0;
   //          for(int k=0; k<MAX_OUTSTANDING_TLPs; k++) outstanding_tlps[k].valid <= 1'b0;
   //      end else if (engine_enable) begin
   //          if (req_add_outstanding && outstanding_cnt < MAX_OUTSTANDING_TLPs) begin
   //              outstanding_tlps[outstanding_ptr] <= req_add_data;
   //              outstanding_ptr <= outstanding_ptr + 1; 
   //          end
            
   //          if (req_remove_outstanding) begin
   //              for(int i=0; i<MAX_OUTSTANDING_TLPs; i++) begin
   //                  if (outstanding_tlps[i].valid && (outstanding_tlps[i].tag == req_remove_tag)) begin
   //                      outstanding_tlps[i].valid <= 1'b0;
   //                  end
   //              end
   //          end
            
   //          if (req_add_outstanding && !req_remove_outstanding && outstanding_cnt < MAX_OUTSTANDING_TLPs)
   //              outstanding_cnt <= outstanding_cnt + 1;
   //          else if (!req_add_outstanding && req_remove_outstanding && outstanding_cnt > 0)
   //              outstanding_cnt <= outstanding_cnt - 1;
   //      end
   //  end

   //  //=============================================================
   //  // PCIe TLP to UCIe FLIT conversion
   //  //=============================================================
   //  always_ff @(posedge clk or negedge rst_n) begin
   //      if (!rst_n) begin
   //          flit_idx <= '0;
   //          req_add_outstanding <= 1'b0;
   //          req_add_data <= '0;
   //          converted_flit <= '0;
   //      end else if (engine_enable) begin
   //          req_add_outstanding <= 1'b0;

   //          current_tlp <= tlp_reg_out;
            
   //          if (!rx_tlp_fifo_empty) begin 
   //              if (total_flit == 1) begin
   //                  converted_flit.header.typ <= TLP_START_ONLY;
   //              end else begin
   //                  if (flit_idx == 0) begin
   //                      converted_flit.header.typ <= TLP_START;
   //                  end else if (flit_idx == total_flit-1) begin
   //                      converted_flit.header.typ <= TLP_END;
   //                  end else begin
   //                      converted_flit.header.typ <= TLP_FRAGMENT;
   //                  end
   //              end
                
   //              if (flit_idx >= total_flit - 1) begin
   //                  flit_idx <= 0;
   //              end else begin
   //                  flit_idx <= flit_idx + 1;
   //              end
                
   //              converted_flit.header.protocol_id <= PROTOCOL_PCIE; 
   //              converted_flit.header.fmt <= FLIT_68B_STD;
   //              converted_flit.data <= current_tlp.data[(base_idx + FLIT_WIDTH - 1) -: FLIT_WIDTH]; 
   //              converted_flit.valid <= 1'b1;
   //              converted_flit.timestamp <= current_tlp.timestamp;
                
   //              if ((current_tlp.header.typ == TLP_MEM_READ_32 || current_tlp.header.typ == TLP_MEM_READ_64) && flit_idx == 0) begin
   //                  if (outstanding_cnt < MAX_OUTSTANDING_TLPs) begin
   //                      req_add_outstanding <= 1'b1;
   //                      req_add_data.valid <= 1'b1;
   //                      req_add_data.timestamp <= current_tlp.timestamp;
   //                      req_add_data.tag <= current_tlp.header.tag;
   //                  end
   //              end
   //          end else begin
   //              converted_flit.valid <= 1'b0;
   //          end
   //      end
   //  end
    
   //  // =============================================================
   //  // Flit to TLP conversion
   //  // =============================================================
   // always_ff @(posedge clk or negedge rst_n) begin
   //      if (!rst_n) begin
   //          req_remove_outstanding <= 1'b0;
   //          req_remove_tag <= '0;
   //          converted_tlp <= '0;
   //          current_flit <= '0;
   //      end else if (engine_enable) begin
   //          req_remove_outstanding <= 1'b0;
            
   //          converted_tlp.valid <= 1'b0; 

   //          if (!rx_flit_fifo_empty) begin
   //              current_flit <= flit_reg_out;

   //              if(flit_reg_out.valid && (flit_reg_out.header.protocol_id == PROTOCOL_PCIE)) begin
                    
   //                  // reconstruct TLP DATA
   //                  converted_tlp.data <= flit_reg_out.data; 
                    
   //                  // reconstruct TLP header
   //                  converted_tlp.header.length <= flit_reg_out.data[97:88];
   //                  converted_tlp.header.typ <= tlp_typ_pack'(flit_reg_out.data[87:83]);
   //                  converted_tlp.header.tag <= flit_reg_out.data[102:98];
                    
   //                  converted_tlp.valid <= 1'b1;
   //                  converted_tlp.timestamp <= flit_reg_out.timestamp;
                    
   //                  if (tlp_typ_pack'(flit_reg_out.data[87:83]) == TLP_COMPLETION || 
   //                      tlp_typ_pack'(flit_reg_out.data[87:83]) == TLP_COMPLETION_D) begin
   //                      req_remove_outstanding <= 1'b1;
   //                      req_remove_tag <= flit_reg_out.data[102:98]; 
   //                  end
   //              end
   //          end
   //      end
   //  end
    
    // =============================================================
    // FDI Transmission
    // =============================================================
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            fdi_tx_done <= 1'b0;
            fdi_tx_header <= '0;
            fdi_tx_pld <= '0;
        end else if (engine_enable) begin
            if (fdi_tx_valid) begin
                fdi_tx_header <= converted_flit.header;
                fdi_tx_pld <= converted_flit.data;
                // 只有当数据有效时才拉高 done? 
                if (converted_flit.valid)
                    fdi_tx_done <= 1'b1;
                else
                    fdi_tx_done <= 1'b0;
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
            if (tlp_tx_valid) begin
                tlp_tx_header <= converted_tlp.header;
                tlp_tx_pld <= converted_tlp.data;
                if (converted_tlp.valid)
                    tlp_tx_done <= 1'b1;
                else
                    tlp_tx_done <= 1'b0;
            end else begin
                tlp_tx_done <= 1'b0;
            end
        end
    end

endmodule


	
	
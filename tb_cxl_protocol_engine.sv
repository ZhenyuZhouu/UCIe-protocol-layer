`timescale 1ns/1ps
`include ""

import vunit_pkg::*;
import ucie_pkg::*;

module tb_cxl_protocol_engine;

	parameter					periode = 10;

	logic                    	engine_enable,
    logic                    	clk,    
    logic                    	rst_n, 
    // FDI RX (接收来自对端的数据 -> 发送给 CXL 层)
    logic [FLIT_WIDTH-1:0]   	fdi_rx_pld,
    ucie_flit_header_pack    	fdi_rx_header,
    logic                    	fdi_rx_valid,
    logic                   	fdi_rx_done, // 反压信号：告诉 PHY 我处理完了

    // FDI TX (发送数据到对端 -> 来自 CXL 层)
    logic [FLIT_WIDTH-1:0]  	fdi_tx_pld,
    ucie_flit_header_pack   	fdi_tx_header,
    logic                   	fdi_tx_valid,
    logic                    	fdi_tx_done, // 物理层反压

    // =========================================================================
    // 2. CXL Protocol Interfaces (User Logic)
    // =========================================================================

    // --- CXL.io (PCIe) ---
    // Tx Path (CXL -> FDI)
    logic [255:0]           	cxl_io_rx_pld, 
    ucie_flit_header_pack   	cxl_io_rx_header,
    logic                   	cxl_io_rx_valid,
    logic                   	cxl_io_rx_done,

    // Rx Path (FDI -> CXL)
    logic [255:0]				cxl_io_tx_pld,
    ucie_flit_header_pack		cxl_io_tx_header,
    logic						cxl_io_tx_valid,
    logic                    	cxl_io_tx_done,

    // --- CXL.cache ---
    // Tx Path
    logic [511:0]            	cxl_cache_rx_pld,
    ucie_flit_header_pack    	cxl_cache_rx_header,
    logic                    	cxl_cache_rx_valid,
    logic                   	cxl_cache_rx_done,

    // Rx Path
    logic [511:0]           	cxl_cache_tx_pld,
    ucie_flit_header_pack   	cxl_cache_tx_header,
    logic                   	cxl_cache_tx_valid,
    logic                    	cxl_cache_tx_done,

    // --- CXL.mem ---
    // Tx Path
    logic [511:0]            	cxl_mem_rx_pld,
    ucie_flit_header_pack    	cxl_mem_rx_header,
    logic                    	cxl_mem_rx_valid,
    logic                   	cxl_mem_rx_done,

    // Rx Path
    logic [511:0]           	cxl_mem_tx_pld,
    ucie_flit_header_pack   	cxl_mem_tx_header,
    logic                   	cxl_mem_tx_valid,
    logic                    	cxl_mem_tx_done

	cxl_protocol_engine #(
		.FLIT_WIDTH				(256),
		.MAX_OUTSTANDING_TLPs	(8)
		) dut (
		.engine_enable			(engine_enable),
		.clk					(clk),
		.rst_n					(rst_n),
		.fdi_rx_pld				(fdi_rx_pld),
		.fdi_rx_header 			(fdi_rx_header),
		.fdi_rx_valid 			(fdi_rx_valid),
		.fdi_rx_done 			(fdi_rx_done),
		.fdi_tx_pld 			(fdi_tx_pld),
		.fdi_tx_header 			(fdi_tx_header),
		.fdi_tx_valid 			(fdi_tx_valid),
		.fdi_tx_done 			(fdi_tx_done),
		.cxl_io_rx_pld 			(cxl_io_rx_pld),
		.cxl_io_rx_header		(cxl_io_rx_header),
		.cxl_io_rx_valid 		(cxl_io_rx_valid),
		.cxl_io_rx_done 		(cxl_io_rx_done),
		.cxl_io_tx_pld			(cxl_io_tx_pld),
		.cxl_io_tx_header 		(cxl_io_tx_header),
		.cxl_io_tx_valid 		(cxl_io_tx_valid),
		.cxl_io_tx_done 		(cxl_io_tx_done),
		.cxl_mem_rx_pld 		(cxl_mem_rx_pld),
		.cxl_mem_rx_header		(cxl_mem_rx_header),
		.cxl_mem_rx_valid 		(cxl_mem_rx_valid),
		.cxl_mem_rx_done 		(cxl_mem_rx_done),
		.cxl_mem_tx_pld			(cxl_mem_tx_pld),
		.cxl_mem_tx_header 		(cxl_mem_tx_header),
		.cxl_mem_tx_valid 		cxl_mem_tx_valid
		.cxl_mem_tx_done 		(cxl_mem_tx_done),
		.cxl_cahce_rx_pld 		(cxl_cahce_rx_pld),
		.cxl_cahce_rx_header	(cxl_cahce_rx_header),
		.cxl_cache_rx_valid 	(cxl_cache_rx_valid),
		.cxl_cache_rx_done 		(cxl_cache_rx_done),
		.cxl_cache_tx_pld		(cxl_cache_tx_pld),
		.cxl_cache_tx_header 	(cxl_cache_tx_header),
		.cxl_cache_tx_valid 	(cxl_cache_tx_valid),
		.cxl_cache_tx_done 		(cxl_cache_tx_done),
		);

	initial begin
		clk = 0;
		forever #(periode/2) clk = ~clk;
	end
	//=========================
    // Tasks
    //=========================
    task send_tlp(
        input pcie_tlp_header_pack header,
        input logic [255:0] payload
    );
        begin
            $display("Sending PCIe TLP...");
            @(posedge clk);
            tlp_rx_valid <= 1'b1;
            tlp_rx_header <= header;
            tlp_rx_pld <= payload;
            @(posedge clk);
            tlp_rx_valid <= 1'b0;
            tlp_rx_pld <= '0;
            tlp_rx_header <= '0;
        end
    endtask

    task send_flit(
        input ucie_flit_header_pack header,
        input logic [FLIT_WIDTH-1:0] data
    );
        begin
            $display("Sending UCIe FLIT...");
            @(posedge clk);
            fdi_rx_valid <= 1'b1;
            fdi_rx_header <= header;
            fdi_rx_data <= data;
            wait(fdi_rx_done == 1'b1); 
            @(posedge clk);
            fdi_rx_valid <= 1'b0;
            fdi_rx_header <= '0;
            fdi_rx_data <= '0;
        end
    endtask

    task setup(

    	);
    begin
    	rst_n <= 1'b0;
    	cxl_io_rx_valid <= 1'b0;
    	cxl_io_tx_valid <= 1'b0;
    	cxl_mem_rx_valid <= 1'b0;
    	cxl_mem_tx_valid <= 1'b0;
    	cxl_cache_rx_valid <= 1'b0;
    	cxl_cache_tx_valid <= 1'b0;
    	fdi_rx_valid <= 1'b0;
    	fdi_tx_valid <= 1'b0;
    	engine_enable <= 1'b0;
    	#100
    	engine_enable <= 1'b1;
    	rst_n <= 1'b1;
    	#20
    end

endmodule : tb_cxl_protocol_engine
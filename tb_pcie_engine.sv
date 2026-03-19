`timescale 1ns/1ps

`include "D:/VUnit/vunit/vunit/verilog/include/vunit_defines.svh"

import vunit_pkg::*;
import ucie_pkg::*;

module tb_pcie_engine;


    // parameters
    parameter FLIT_WIDTH = 256;
    parameter CLK_PERIOD = 10;

    logic clk;
    logic rst_n;
    logic engine_enable;

    logic [255:0]        tlp_rx_pld;
    pcie_tlp_header_pack tlp_rx_header;
    logic                tlp_rx_valid;
    logic                tlp_rx_done;

    logic [255:0]        tlp_tx_pld;
    pcie_tlp_header_pack tlp_tx_header;
    logic                tlp_tx_valid;
    logic                tlp_tx_done;

    ucie_flit_header_pack fdi_tx_header;
    logic [FLIT_WIDTH-1:0] fdi_tx_data;
    logic                  fdi_tx_valid_req;
    logic                  fdi_tx_done_ack;

    ucie_flit_header_pack fdi_rx_header;
    logic [FLIT_WIDTH-1:0] fdi_rx_data;
    logic                  fdi_rx_done;
    logic                  fdi_rx_valid;

    // DUT
    pcie_protocol_engine #(
        .FLIT_WIDTH(FLIT_WIDTH),
        .MAX_OUTSTANDING_TLPs(6)
    ) dut (
        .engine_enable (engine_enable),
        .clk           (clk),
        .rst_n         (rst_n),
        .tlp_rx_pld    (tlp_rx_pld),
        .tlp_rx_header (tlp_rx_header),
        .tlp_rx_valid  (tlp_rx_valid),
        .tlp_rx_done   (tlp_rx_done),
        .tlp_tx_pld    (tlp_tx_pld),
        .tlp_tx_header (tlp_tx_header),
        .tlp_tx_valid  (tlp_tx_valid),
        .tlp_tx_done   (tlp_tx_done),
        .fdi_tx_header (fdi_tx_header),
        .fdi_tx_data   (fdi_tx_data),
        .fdi_tx_valid  (fdi_tx_valid_req),
        .fdi_tx_done   (fdi_tx_done_ack),
        .fdi_rx_header (fdi_rx_header),
        .fdi_rx_data   (fdi_rx_data),
        .fdi_rx_done   (fdi_rx_done),
        .fdi_rx_valid  (fdi_rx_valid)
    );

    // clk generator
    initial begin
        clk = 0;
        forever #(CLK_PERIOD/2) clk = ~clk;
    end

    // Tasks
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
    
    // Setup 任务
    task setup();
        rst_n = 0;
        engine_enable = 0;
        tlp_rx_valid = 0;
        fdi_rx_valid = 0;
        fdi_tx_valid_req = 0;
        tlp_tx_valid = 0;
        #100;
        rst_n = 1;
        engine_enable = 1;
        #20;
    endtask

   // =========================================================
    // test module
    // =========================================================
    `TEST_SUITE begin
        
        `TEST_CASE("test_tlp_to_flit") begin
            setup(); 
            
            $display("Running TLP to FLIT test...");
            send_tlp('{fmt: DATA_4DW, typ: TLP_MEM_READ_64, length: 10'd4, tag: 6'd10}, '0);
            
            fdi_tx_valid_req <= 1'b1;
            
            fork : wait_for_flit
                begin
                    wait(fdi_tx_done_ack == 1'b1);
                    $display("Success: FLIT output detected!");
                end
                begin
                    repeat(50) @(posedge clk);
                    $display("Timeout waiting for FLIT...");
                end
            join_any
            disable wait_for_flit;

            `CHECK_EQUAL(fdi_tx_done_ack, 1'b1, "Error: FLIT output not detected (Timeout)");
            
            @(posedge clk);
            fdi_tx_valid_req <= 1'b0;
        end

        `TEST_CASE("test_flit_to_tlp") begin
            logic [255:0] dummy_data; 
            setup();
            
            dummy_data = '0;
            dummy_data[255:16] = 240'hFACE_FEED_CAFE_BABE; 
            dummy_data[97:88] = 10'd4; 
            dummy_data[87:83] = 5'b00110; 
            dummy_data[102:98] = 5'd10; // Tag = 10

            $display("Running FLIT to TLP test...");
            send_flit('{protocol_id: PROTOCOL_PCIE, fmt: FLIT_68B_STD, typ: TLP_START_ONLY}, dummy_data);
            tlp_tx_valid <= 1'b1;
            fork : wait_for_tlp
                begin
                    wait(tlp_tx_done == 1'b1);
                    $display("Success: TLP output detected!");
                end
                begin
                    repeat(50) @(posedge clk);
                    $display("Timeout waiting for TLP...");
                end
            join_any
            disable wait_for_tlp;

            `CHECK_EQUAL(tlp_tx_header.tag, 6'd10, "Tag mismatch!");
            
            @(posedge clk);
            tlp_tx_valid <= 1'b0;
        end

    end

    `WATCHDOG(1ms);

endmodule
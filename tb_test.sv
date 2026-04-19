`timescale 1ns/1ps

// Testbench for ucie_protocol_wrapper.sv

module tb_ucie_protocol_wrapper;

  // Parameters for clock and reset
  reg clk;
  reg rst_n;

  // Parameters - adjust widths based on actual interface
  parameter DATA_WIDTH = 64;
  parameter PKT_WIDTH  = 128;

  // DUT interface signals
  reg  [PKT_WIDTH-1:0] tx_data;
  reg                  tx_valid;
  wire                 tx_ready;
  wire [PKT_WIDTH-1:0] rx_data;
  wire                 rx_valid;
  reg                  rx_ready;

  // protocol select (example, modify by actual design)
  reg [1:0] protocol_sel; // 00: CXL, 01: PCIe, 10: UCIE (for example)

  // Instantiate Design Under Test (DUT)
  ucie_protocol_wrapper dut (
    .clk        (clk),
    .rst_n      (rst_n),
    .tx_data    (tx_data),
    .tx_valid   (tx_valid),
    .tx_ready   (tx_ready),
    .protocol_sel(protocol_sel),
    .rx_data    (rx_data),
    .rx_valid   (rx_valid),
    .rx_ready   (rx_ready)
  );

  // Clock generation
  initial begin
    clk = 0;
    forever #5 clk = ~clk; // 100MHz clock
  end

  // Reset generation
  initial begin
    rst_n = 0;
    #20;
    rst_n = 1;
  end

  // Task to send a packet
  task send_pkt(input [PKT_WIDTH-1:0] pkt);
    begin
      @(negedge clk);
      tx_data  = pkt;
      tx_valid = 1;
      wait(tx_ready == 1);
      @(negedge clk);
      tx_valid = 0;
      tx_data  = 0;
    end
  endtask

  // Task to receive a packet
  task recv_pkt(output [PKT_WIDTH-1:0] pkt);
    begin
      rx_ready = 1;
      wait(rx_valid == 1);
      pkt = rx_data;
      @(negedge clk);
      rx_ready = 0;
    end
  endtask

  // Protocol stimulus
  initial begin
    // Wait reset de-assertion
    tx_data   = 0;
    tx_valid  = 0;
    rx_ready  = 0;
    protocol_sel = 0;
    @(posedge rst_n);

    // Test CXL protocol (protocol_sel = 2'b00)
    protocol_sel = 2'b00;
    $display("=== Testing CXL Protocol ===");
    send_pkt(128'hAABB_CCDD_1122_3344_5566_7788_99AA_BBCC);
    #10;
    recv_pkt();

    // Test PCIe protocol (protocol_sel = 2'b01)
    protocol_sel = 2'b01;
    $display("=== Testing PCIe Protocol ===");
    send_pkt(128'h2233_4455_6677_8899_AABB_CCDD_EEFF_0011);
    #10;
    recv_pkt();

    // Test UCIE protocol (protocol_sel = 2'b10)
    protocol_sel = 2'b10;
    $display("=== Testing UCIE Protocol ===");
    send_pkt(128'hDEAD_BEEF_1234_5678_9ABC_DEF0_1357_2468);
    #10;
    recv_pkt();

    $display("All protocol tests complete.");
    #20;
    $finish;
  end

  // Monitor for received packets
  always @(posedge clk) begin
    if (rx_valid && rx_ready) begin
      $display("Time %0t: Received Packet: %h, Protocol: %b", $time, rx_data, protocol_sel);
    end
  end

endmodule
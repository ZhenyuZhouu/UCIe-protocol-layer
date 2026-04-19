`timescale 1ns/1ps
import ucie_pkg::*; 

module tb_ucie_protocol_wrapper();

    // ----------------------------------------------------
    // Parameters
    // ----------------------------------------------------
    parameter NUM_PROTOCOLS = 4;
    parameter FLIT_WIDTH = 256;
    parameter MAX_OUTSTANDING_TLPs = 6;

    // ----------------------------------------------------
    // Signals
    // ----------------------------------------------------
    logic clk;    
    logic rst_n;  
    logic engine_enable;

    // pre protocol interface (Upper Layer)
    ul_generic_header_pack  ul_rx_header;
    logic [1023:0]          ul_rx_pld;
    logic                   ul_rx_valid;
    logic                   ul_rx_done;

    ul_generic_header_pack  ul_tx_header;
    logic [1023:0]          ul_tx_pld;
    logic                   ul_tx_done;
    logic                   ul_tx_valid;

    // FDI Interface
    ucie_flit_header_pack   fdi_rx_header;
    logic [1023:0]          fdi_rx_pld;
    logic                   fdi_rx_valid;
    logic                   fdi_rx_done;

    ucie_flit_header_pack   fdi_tx_header;
    logic [1023:0]          fdi_tx_pld;
    logic                   fdi_tx_done;
    logic                   fdi_tx_valid;

    // ----------------------------------------------------
    // DUT Instantiation
    // ----------------------------------------------------
    ucie_protocol_wrapper #(
        .NUM_PROTOCOLS(NUM_PROTOCOLS),
        .FLIT_WIDTH(FLIT_WIDTH),
        .MAX_OUTSTANDING_TLPs(MAX_OUTSTANDING_TLPs)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .engine_enable(engine_enable),
        
        .ul_rx_header(ul_rx_header),
        .ul_rx_pld(ul_rx_pld),
        .ul_rx_valid(ul_rx_valid),
        .ul_rx_done(ul_rx_done),
        
        .ul_tx_header(ul_tx_header),
        .ul_tx_pld(ul_tx_pld),
        .ul_tx_done(ul_tx_done),
        .ul_tx_valid(ul_tx_valid),
        
        .fdi_rx_header(fdi_rx_header),
        .fdi_rx_pld(fdi_rx_pld),
        .fdi_rx_valid(fdi_rx_valid),
        .fdi_rx_done(fdi_rx_done),
        
        .fdi_tx_header(fdi_tx_header),
        .fdi_tx_pld(fdi_tx_pld),
        .fdi_tx_done(fdi_tx_done),
        .fdi_tx_valid(fdi_tx_valid)
    );

    // ----------------------------------------------------
    // Clock Generation
    // ----------------------------------------------------
    initial begin
        clk = 0;
        forever #5 clk = ~clk; // 100MHz Clock
    end

    // ----------------------------------------------------
    // Testbench Tasks
    // ----------------------------------------------------

    // Task: UL 发送数据到 Wrapper (TX方向)
    task send_ul_to_fdi(input logic [2:0] protocol, input logic [1023:0] payload);
        begin
            @(posedge clk);
            ul_rx_header.protocol_id = protocol;
            ul_rx_pld = payload;
            ul_rx_valid = 1;      // 告知Wrapper有数据
            fdi_tx_valid = 1;     // 模拟PHY准备好接收

            // 等待 Wrapper 吸收数据
            wait(ul_rx_done == 1'b1);
            @(posedge clk);
            ul_rx_valid = 0;

            // 等待 Wrapper 将数据发往 FDI
            wait(fdi_tx_done == 1'b1);
            $display("[%0t] [TX] Payload sent to FDI. Protocol: %0d, Payload: %h", $time, protocol, fdi_tx_pld);
            @(posedge clk);
            
            // 注意: CXL.mem 和 CXL.cache 在引擎中会被拆成两次256bit发送
            // 这里为了简化演示，仅捕获第一次握手，实际可能需要再 wait 一次 fdi_tx_done
            if (protocol == PROTOCOL_CXL_MEM || protocol == PROTOCOL_CXL_CACHE) begin
                wait(fdi_tx_done == 1'b1);
                $display("[%0t] [TX] 2nd Flit sent to FDI. Protocol: %0d, Payload: %h", $time, protocol, fdi_tx_pld);
                @(posedge clk);
            end

            fdi_tx_valid = 0;
        end
    endtask

    // Task: FDI 发送数据到 Wrapper (RX方向)
    task send_fdi_to_ul(input logic [2:0] protocol, input logic [1023:0] payload_flit1, input logic [1023:0] payload_flit2);
        begin
            @(posedge clk);
            ul_tx_valid = 1; // 模拟上层准备好接收

            // 发送第一个 Flit
            fdi_rx_header.protocol_id = protocol;
            fdi_rx_pld = payload_flit1;
            fdi_rx_valid = 1;
            wait(fdi_rx_done == 1'b1);
            @(posedge clk);

            // 对于 CXL.cache / mem，需要两个 Flit 才能拼成 512bit
            if (protocol == PROTOCOL_CXL_MEM || protocol == PROTOCOL_CXL_CACHE) begin
                fdi_rx_pld = payload_flit2;
                wait(fdi_rx_done == 1'b1);
                @(posedge clk);
            end
            
            fdi_rx_valid = 0;

            // 等待数据传递给 Upper Layer
            wait(ul_tx_done == 1'b1);
            $display("[%0t] [RX] Payload received at UL. Protocol: %0d, Payload: %h", $time, protocol, ul_tx_pld);
            @(posedge clk);
            ul_tx_valid = 0;
        end
    endtask

    // ----------------------------------------------------
    // Main Test Sequence
    // ----------------------------------------------------
    initial begin
        // 1. 初始化信号
        rst_n = 0;
        engine_enable = 0;
        
        ul_rx_header = '0;
        ul_rx_pld = '0;
        ul_rx_valid = 0;
        ul_tx_valid = 0;
        
        fdi_rx_header = '0;
        fdi_rx_pld = '0;
        fdi_rx_valid = 0;
        fdi_tx_valid = 0;

        // 2. 复位
        #20;
        rst_n = 1;
        #10;
        engine_enable = 1;
        $display("==================================================");
        $display("[%0t] Reset Complete. Engine Enabled.", $time);
        $display("==================================================");

        // ------------------------------------------------
        // 测试 1: CXL.io (256-bit) TX
        // ------------------------------------------------
        $display("\n--- Testing CXL.io TX (UL -> FDI) ---");
        send_ul_to_fdi(PROTOCOL_CXL_IO, 1024'hAABBCCDD_11223344_55667788_9900AABB);

        // ------------------------------------------------
        // 测试 2: CXL.io (256-bit) RX
        // ------------------------------------------------
        $display("\n--- Testing CXL.io RX (FDI -> UL) ---");
        send_fdi_to_ul(PROTOCOL_CXL_IO, 1024'h12345678_87654321, 1024'h0);

        // ------------------------------------------------
        // 测试 3: CXL.cache (512-bit) TX
        // ------------------------------------------------
        $display("\n--- Testing CXL.cache TX (UL -> FDI) ---");
        // Upper layer 提供 512bit 数据
        send_ul_to_fdi(PROTOCOL_CXL_CACHE, {256'hFFFF_EEEE, 256'hDDDD_CCCC});

        // ------------------------------------------------
        // 测试 4: CXL.cache (512-bit) RX
        // ------------------------------------------------
        $display("\n--- Testing CXL.cache RX (FDI -> UL) ---");
        // 物理层需要连续发送两拍 256bit 才能凑齐 512bit 发给 Upper Layer
        send_fdi_to_ul(PROTOCOL_CXL_CACHE, 1024'h1111_2222, 1024'h3333_4444);

        // ------------------------------------------------
        // 测试 5: CXL.mem (512-bit) TX
        // ------------------------------------------------
        $display("\n--- Testing CXL.mem TX (UL -> FDI) ---");
        send_ul_to_fdi(PROTOCOL_CXL_MEM, {256'hAAAA_BBBB, 256'hCCCC_DDDD});

        // ------------------------------------------------
        // 测试 6: CXL.mem (512-bit) RX
        // ------------------------------------------------
        $display("\n--- Testing CXL.mem RX (FDI -> UL) ---");
        send_fdi_to_ul(PROTOCOL_CXL_MEM, 1024'h5555_6666, 1024'h7777_8888);

        #100;
        $display("==================================================");
        $display("[%0t] Simulation Finished Successfully.", $time);
        $display("==================================================");
        $finish;
    end

    // Timeout logic to prevent infinite loops
    initial begin
        #5000;
        $display("[%0t] ERROR: Simulation Timeout!", $time);
        $finish;
    end

endmodule
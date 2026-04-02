`timescale 1ns/1ps
import ucie_pkg::*;

module tb_ucie_protocol_wrapper;

    // -----------------------------------------------------------
    // 信号定义
    // -----------------------------------------------------------
    logic clk;
    logic rst_n;
    
    // User Logic Interfaces
    ul_generic_header_pack  ul_rx_header;
    logic [1023:0]          ul_rx_pld;
    logic                   ul_rx_valid;
    logic                   ul_rx_done;

    ul_generic_header_pack  ul_tx_header;
    logic [1023:0]          ul_tx_pld;
    logic                   ul_tx_done;
    logic                   ul_tx_valid;

    // FDI Interfaces
    ucie_flit_header_pack   fdi_rx_header;
    logic [1023:0]          fdi_rx_pld;
    logic                   fdi_rx_valid;
    logic                   fdi_rx_done;

    ucie_flit_header_pack   fdi_tx_header;
    logic [1023:0]          fdi_tx_pld;
    logic                   fdi_tx_done;
    logic                   fdi_tx_valid;

    // -----------------------------------------------------------
    // DUT (Device Under Test) 例化
    // -----------------------------------------------------------
    ucie_protocol_wrapper #(
        .NUM_PROTOCOLS(4)
    ) dut (
        .clk            (clk),
        .rst_n          (rst_n),
        
        // Upper Layer
        .ul_rx_header   (ul_rx_header),
        .ul_rx_pld      (ul_rx_pld),
        .ul_rx_valid    (ul_rx_valid),
        .ul_rx_done     (ul_rx_done),
        .ul_tx_header   (ul_tx_header),
        .ul_tx_pld      (ul_tx_pld),
        .ul_tx_done     (ul_tx_done),
        .ul_tx_valid    (ul_tx_valid),

        // FDI
        .fdi_rx_header  (fdi_rx_header),
        .fdi_rx_pld     (fdi_rx_pld),
        .fdi_rx_valid   (fdi_rx_valid),
        .fdi_rx_done    (fdi_rx_done),
        .fdi_tx_header  (fdi_tx_header),
        .fdi_tx_pld     (fdi_tx_pld),
        .fdi_tx_done    (fdi_tx_done),
        .fdi_tx_valid   (fdi_tx_valid)
    );

    // -----------------------------------------------------------
    // 时钟与复位生成
    // -----------------------------------------------------------
    initial begin
        clk = 0;
        forever #5 clk = ~clk; // 100MHz 
    end

    initial begin
        rst_n = 0;
        #20 rst_n = 1;
    end

    // -----------------------------------------------------------
    // 主测试流程
    // -----------------------------------------------------------
    initial begin
        // 初始化信号
        ul_rx_valid  = 0;
        ul_rx_pld    = '0;
        ul_rx_header = '0;
        ul_tx_valid  = 1; // User Logic 始终准备好接收
        
        fdi_rx_valid = 0;
        fdi_rx_pld   = '0;
        fdi_rx_header= '0;
        fdi_tx_valid = 1; // PHY 始终准备好发送

        // 等待复位释放
        @(posedge rst_n);
        @(posedge clk);
        $display("--- Reset Released ---");

        // =======================================================
        // TEST 1: User Logic 向底层发送一个 PCIe TLP
        // =======================================================
        $display("--- Test 1: Sending PCIe TLP from User Logic ---");
        
        ul_rx_header.protocol_id = PROTOCOL_PCIE;
        // 伪造一个简单的 3DW PCIe Header (Raw Header 放入泛型结构中)
        ul_rx_header.raw_header[87:83] = TLP_MEM_WRITE_32; 
        ul_rx_header.raw_header[97:88] = 10'd1; // Length = 1 DW
        ul_rx_pld = 1024'hDEADBEEF_12345678;    // 伪造的数据
        ul_rx_valid = 1;

        // 等待 Wrapper 握手接收
        wait(ul_rx_done == 1'b1);
        @(posedge clk);
        ul_rx_valid = 0; // 发送完毕
        $display("User Logic TX: PCIe Packet Accpeted by Wrapper.");

        // 观察底层 FDI 是否输出了 Flit
        // 实际仿真中你可以在波形图里看 fdi_tx_done 和 fdi_tx_pld 的跳变
        #100;

        // =======================================================
        // TEST 2: 底层 PHY 向 Wrapper 发送一个 CXL.mem Flit
        // =======================================================
        $display("--- Test 2: Receiving CXL.mem Flit from FDI ---");
        
        fdi_rx_header.protocol_id = PROTOCOL_CXL_MEM;
        fdi_rx_header.typ = TLP_START_ONLY; // 单拍包
        fdi_rx_pld = 1024'hCAFEBABE_87654321;
        fdi_rx_valid = 1;

        wait(fdi_rx_done == 1'b1);
        @(posedge clk);
        fdi_rx_valid = 0;
        $display("FDI RX: CXL.mem Flit Accepted by Wrapper.");

        // 观察顶层 User Logic 是否收到了解析后的 TLP
        // 查看 ul_tx_valid, ul_tx_pld, ul_tx_header
        #100;

        $display("--- Simulation Finished ---");
        $finish;
    end

    // -----------------------------------------------------------
    // Monitor 监视器打印
    // -----------------------------------------------------------
    always @(posedge clk) begin
        if (fdi_tx_done) begin
            $display("[Time %0t] FDI TX Output: Protocol=%0d, Typ=%0d", 
                     $time, fdi_tx_header.protocol_id, fdi_tx_header.typ);
        end
        if (ul_tx_done && ul_tx_valid) begin // 注意此时的 done 表示 wrapper 要发，valid表示 UL 接收了
            $display("[Time %0t] User Logic RX Output: Protocol=%0d, PLD[63:0]=%h", 
                     $time, ul_tx_header.protocol_id, ul_tx_pld[63:0]);
        end
    end

endmodule
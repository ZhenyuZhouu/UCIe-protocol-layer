`timescale 1ns/1ps

module tb_pcie_engine;

    import ucie_pkg::*;

    // ------------------------------------------------
    // parameters
    // ------------------------------------------------
    parameter FLIT_WIDTH = 256;
    parameter CLK_PERIOD = 10; // 100MHz

    // ------------------------------------------------
    // 信号声明
    // ------------------------------------------------
    logic clk;
    logic rst_n;
    logic engine_enable;

    // PCIe TLP Interface (RX - Input to DUT)
    logic [255:0]        tlp_rx_pld;
    pcie_tlp_header_pack tlp_rx_header; // 使用 pkg 中的结构体
    logic                tlp_rx_valid;
    logic                tlp_rx_done;

    // PCIe TLP Interface (TX - Output from DUT)
    logic [255:0]        tlp_tx_pld;
    pcie_tlp_header_pack tlp_tx_header; // 使用 pkg 中的结构体
    logic                tlp_tx_valid; 
    logic                tlp_tx_done;

    // UCIe FLIT Interface (TX - Output from DUT)
    ucie_flit_header_pack fdi_tx_header; // 使用 pkg 中的结构体
    logic [FLIT_WIDTH-1:0] fdi_tx_data;
    logic                  fdi_tx_valid_req; // 模拟 Link Layer 的 Ready/Valid
    logic                  fdi_tx_done_ack;

    // UCIe FLIT Interface (RX - Input to DUT)
    ucie_flit_header_pack fdi_rx_header; // 使用 pkg 中的结构体
    logic [FLIT_WIDTH-1:0] fdi_rx_data;
    logic                  fdi_rx_done;
    logic                  fdi_rx_valid;

    // ------------------------------------------------
    // DUT 实例化
    // ------------------------------------------------
    pcie_protocol_engine #(
        .FLIT_WIDTH(FLIT_WIDTH),
        .MAX_OUTSTANDING_TLPs(6)
    ) dut (
        .engine_enable (engine_enable),
        .clk           (clk),
        .rst_n         (rst_n),
        
        // PCIe RX
        .tlp_rx_pld    (tlp_rx_pld),
        .tlp_rx_header (tlp_rx_header),
        .tlp_rx_valid  (tlp_rx_valid),
        .tlp_rx_done   (tlp_rx_done),
        
        // PCIe TX
        .tlp_tx_pld    (tlp_tx_pld),
        .tlp_tx_header (tlp_tx_header),
        .tlp_tx_valid  (tlp_tx_valid),
        .tlp_tx_done   (tlp_tx_done),
        
        // UCIe FDI TX 
        .fdi_tx_header (fdi_tx_header),
        .fdi_tx_data   (fdi_tx_data),
        .fdi_tx_valid  (fdi_tx_valid_req), // 注意：这是 input，表示 Link 层准备好接收
        .fdi_tx_done   (fdi_tx_done_ack),  // 这是 output，表示 DUT 输出了数据
        
        // UCIe FDI RX 
        .fdi_rx_header (fdi_rx_header),
        .fdi_rx_data   (fdi_rx_data),
        .fdi_rx_done   (fdi_rx_done),
        .fdi_rx_valid  (fdi_rx_valid)
    );

    // ------------------------------------------------
    // 时钟生成
    // ------------------------------------------------
    initial begin
        clk = 0;
        forever #(CLK_PERIOD/2) clk = ~clk;
    end

    // ------------------------------------------------
    // Task: 发送 PCIe TLP
    // ------------------------------------------------
    task send_tlp(
        input pcie_tlp_header_pack header,
        input logic [255:0] payload
    );
        begin
            $display("[Time %0t] Sending PCIe TLP: Tag=%0d, Type=%s, Len=%0d", 
                     $time, header.tag, header.typ.name(), header.length); // 使用 .name() 打印枚举名
            @(posedge clk);
            tlp_rx_valid <= 1'b1;
            tlp_rx_header <= header;
            tlp_rx_pld <= payload;
            
            // 简单的握手逻辑：只要 DUT 没说 done (即 FIFO 没满)，就保持一拍
            // 如果你的 DUT 需要更复杂的握手，在这里修改
            @(posedge clk);
            tlp_rx_valid <= 1'b0;
            tlp_rx_pld <= '0;
            tlp_rx_header <= '0; // 清零结构体
        end
    endtask

    // ------------------------------------------------
    // Task: 发送 UCIe FLIT
    // ------------------------------------------------
    task send_flit(
        input ucie_flit_header_pack header,
        input logic [FLIT_WIDTH-1:0] data
    );
        begin
            $display("[Time %0t] Sending UCIe FLIT: Proto=%s, Type=%s", 
                     $time, header.protocol_id.name(), header.typ.name());
            @(posedge clk);
            fdi_rx_valid <= 1'b1;
            fdi_rx_header <= header;
            fdi_rx_data <= data;
            
            // 等待 DUT 的 FIFO 接收 (fdi_rx_done)
            wait(fdi_rx_done == 1'b1); 
            @(posedge clk);
            fdi_rx_valid <= 1'b0;
            fdi_rx_header <= '0; // 清零结构体
            fdi_rx_data <= '0;
        end
    endtask

    // ------------------------------------------------
    // 主测试流程
    // ------------------------------------------------
    initial begin
        // 1. 初始化
        rst_n = 0;
        engine_enable = 0;
        tlp_rx_valid = 0;
        tlp_rx_pld = 0;
        tlp_rx_header = '0; 
        tlp_tx_valid = 0;
        fdi_tx_valid_req = 0;
        fdi_rx_valid = 0;
        fdi_rx_header = '0;
        fdi_rx_data = 0;

        #100;
        rst_n = 1;
        #20;
        $display("[Time %0t] Reset released.", $time);
        
        engine_enable = 1;
        $display("[Time %0t] Engine Enabled.", $time);
        #50;

        // ============================================================
        // CASE 1: PCIe TLP -> UCIe FLIT (Memory Read 64)
        // ============================================================
        $display("\n--- CASE 1: TLP to FLIT Conversion ---");
        
        // 构造 TLP Header (注意：字段名必须匹配你的 struct)
        // fmt: DATA_4DW, typ: TLP_MEM_READ_64, length: 4 (DW), tag: 10
        send_tlp(
            '{fmt: DATA_4DW, typ: TLP_MEM_READ_64, length: 10'd4, tag: 6'd10},
            256'hAAAA_BBBB_CCCC_DDDD_0000_0000_0000_0000_0000_0000_0000_0000_0000_0000_0000_0000
        );

        #50; // 等待 DUT 处理
        
        // 模拟 Link Layer 请求数据
        @(posedge clk);
        fdi_tx_valid_req <= 1'b1;
        @(posedge clk);
        
        if (fdi_tx_done_ack) begin
            $display("[Time %0t] SUCCESS: FLIT Output Detected.", $time);
            $display("    Data: %h", fdi_tx_data);
            $display("    Header Protocol: %s", fdi_tx_header.protocol_id.name());
        end else begin
            $error("[Time %0t] ERROR: No FLIT output.", $time);
        end
        fdi_tx_valid_req <= 1'b0;

        #100;

        // ============================================================
        // CASE 2: UCIe FLIT -> PCIe TLP (Completion)
        // ============================================================
        $display("\n--- CASE 2: FLIT to TLP Conversion (Completion) ---");
        
        // 构造 FLIT Data，使其能被 DUT 解包为 TLP Header
        // DUT 解包逻辑 (参考你之前的 DUT 代码):
        //   length <= data[97:88]
        //   typ    <= data[87:83]
        //   tag    <= data[102:98]  <-- 注意：DUT 之前取的是5位，你的 struct Tag 是6位。
        //                               请确保 DUT 内部位宽匹配。这里我们按位构造。
        
        logic [255:0] sim_flit_payload;
        sim_flit_payload = '0;
        
        // 模拟 TLP 数据 (Data Payload) 放高位
        sim_flit_payload[255:16] = 240'hFACE_FEED_CAFE_BABE; 
        
        // 模拟 TLP Header 字段放入 FLIT 对应的位位置
        // Length = 4
        sim_flit_payload[97:88] = 10'd4; 
        // Type = TLP_COMPLETION (5'b00110)
        sim_flit_payload[87:83] = 5'b00110; 
        // Tag = 10 (匹配 Case 1 发出的 Outstanding Tag，以便 retire)
        sim_flit_payload[102:98] = 5'd10; 

        // 发送 FLIT
        // Header: Protocol=PCIE, Fmt=68B, Typ=START_ONLY
        send_flit(
            '{protocol_id: PROTOCOL_PCIE, fmt: FLIT_68B_STD, typ: TLP_START_ONLY},
            sim_flit_payload
        );

        #50;
        
        // 模拟 PCIe 侧请求读取数据
        @(posedge clk);
        tlp_tx_valid <= 1'b1;
        @(posedge clk);
        
        if (tlp_tx_done) begin
            $display("[Time %0t] SUCCESS: TLP Output Detected.", $time);
            $display("    Payload: %h", tlp_tx_pld);
            $display("    Tag: %0d (Expected 10)", tlp_tx_header.tag);
            $display("    Type: %s", tlp_tx_header.typ.name());
        end else begin
            $error("[Time %0t] ERROR: No TLP output.", $time);
        end
        tlp_tx_valid <= 1'b0;
        
        #100;
        $finish;
    end

endmodule
`timescale 1ns/1ps

module tb_FIFO;

    // Parameters
    parameter B = 256;
    parameter W = 8;      // 使用较小深度方便仿真

    // DUT接口信号
    logic clk;
    logic rst_n;
    logic wr;
    logic rd;
    logic [B-1:0] w_data;
    logic full;
    logic empty;
    logic [B-1:0] r_data;

    // 时钟产生
    always #5 clk = ~clk;

    // DUT实例化
    FIFO #(
        .B(B),
        .W(W)
    ) dut (
        .clk    (clk),
        .rst_n  (rst_n),
        .wr     (wr),
        .rd     (rd),
        .w_data (w_data),
        .full   (full),
        .empty  (empty),
        .r_data (r_data)
    );

    // 仿真过程
    initial begin
        clk = 0;
        rst_n = 0;
        wr = 0;
        rd = 0;
        w_data = '0;

        // 复位
        #20;
        rst_n = 1;
        #10;

        // 1. 连续写入直到满
        $display("---- Write until full ----");
        for (int i = 0; i < W+2; i++) begin
            @(negedge clk);
            if (!full) begin
                wr = 1;
                w_data = i + 32'hA5A50000;
            end
            else begin
                wr = 1; // 再写一拍测试写满
            end
            rd = 0;
            @(negedge clk);
            wr = 0;
        end

        $display("FIFO should be full: full=%b, empty=%b", full, empty);

        // 2. 连续读取直到空
        #10;
        $display("---- Read until empty ----");
        for (int i = 0; i < W+2; i++) begin
            @(negedge clk);
            if (!empty) begin
                rd = 1;
            end
            else begin
                rd = 1; // 再读一拍，测试读空
            end
            wr = 0;
            @(negedge clk);
            rd = 0;
        end

        $display("FIFO should be empty: full=%b, empty=%b", full, empty);

        // 3. 边界测试：写满后马上读，读空后马上写
        #10;
        $display("---- Boundary test: write-full then read, read-empty then write ----");
        // 先填满
        for (int i = 0; i < W; i++) begin
            @(negedge clk);
            wr = 1;
            w_data = i + 32'hBB000000;
            rd = 0;
        end
        @(negedge clk);
        wr = 0;
        // 写满后，同时读写（验证fifo循环指针）
        for (int i = 0; i < W*2; i++) begin
            @(negedge clk);
            wr = !full;
            w_data = 32'hDD000000 + i;
            rd = !empty;
        end
        wr = 0; rd = 0;

        // 检查最后状态
        #20;
        $display("Final: full=%b, empty=%b", full, empty);
        $finish;
    end

    // 读结果显示
    always_ff @(posedge clk) begin
        if (rd && !empty) begin
            $display("Read @%t: data = 0x%h", $time, r_data);
        end
    end

endmodule
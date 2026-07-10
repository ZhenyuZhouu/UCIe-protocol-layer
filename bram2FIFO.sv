/*
    Async FIFO wrapper based on ft602_dclk_fifo controller.
    - Keep DEPTH semantics with DEPTH = 2**W.
    - External interface is explicit dual-clock.
    - Data RAM is inferred dual-port storage.
*/

module bram2FIFO #(
    parameter B = 256,
    parameter W = 8
)(
    input  logic                 wr_clk,
    input  logic                 rd_clk,
    input  logic                 wrrst_n,
    input  logic                 rdrst_n,
    input  logic                 wr,
    input  logic                 rd,
    input  logic [B-1:0]         w_data,
    output logic                 empty,
    output logic [B-1:0]         r_data,
    output logic                 full
);

    localparam int ADDR_W = (W < 1) ? 1 : W;
    localparam int DEPTH  = (1 << ADDR_W);

    logic                 write_en;
    logic [ADDR_W-1:0]    wr_addr;
    logic                 read_en;
    logic [ADDR_W-1:0]    rd_addr;
    logic                 wr_fifo_full;
    logic                 rd_fifo_nempty;
    logic [ADDR_W:0]      wr_fifo_len;
    logic [ADDR_W:0]      rd_fifo_len;
    logic                 wr_mark;
    logic                 rd_mark;
    logic [B-1:0]         mem [0:DEPTH-1];

    ft602_dclk_fifo #(
        .ADB(ADDR_W),
        .LEN(DEPTH)
    ) u_async_ctrl (
        .wrclk      (wr_clk),
        .wrrst_n    (wrrst_n),
        .fifowr     (wr),
        .wrfifoful  (wr_fifo_full),
        .wrfifolen  (wr_fifo_len),
        .wrmarklen  ({(ADDR_W+1){1'b1}}),
        .wrmark     (wr_mark),
        .rdclk      (rd_clk),
        .rdrst_n    (rdrst_n),
        .fiford     (rd),
        .rdfifonempt(rd_fifo_nempty),
        .rdfifolen  (rd_fifo_len),
        .rdmarklen  ({(ADDR_W+1){1'b0}}),
        .rdmark     (rd_mark),
        .write      (write_en),
        .wraddr     (wr_addr),
        .read       (read_en),
        .rdaddr     (rd_addr)
    );

    always_ff @(posedge wr_clk or negedge wrrst_n) begin
        if (!wrrst_n) begin
            // no-op
        end else if (write_en) begin
            mem[wr_addr] <= w_data;
        end
    end

    always_ff @(posedge rd_clk or negedge rdrst_n) begin
        if (!rdrst_n) begin
            r_data <= '0;
        end else if (read_en) begin
            r_data <= mem[rd_addr];
        end
    end

    assign full  = wr_fifo_full;
    assign empty = ~rd_fifo_nempty;

endmodule
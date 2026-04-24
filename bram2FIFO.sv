/*
    Single-port RAM based FIFO.
    - Memory macro: RM_IHPSG13_1P_512x32_c2_bm_bist
    - Width is implemented by parallel 32-bit slices.
    - Depth semantics keep existing behavior: DEPTH = 2**W.
    - A one-entry write buffer is used to absorb most rd+wr overlaps.
*/

module bram2FIFO #(
    parameter B = 256,
    parameter W = 8
)(
    input  wire                 clk,
    input  wire                 rst_n,
    input  wire                 wr,
    input  wire                 rd,
    input  wire [B-1:0]         w_data,
    output wire                 empty,
    output wire [B-1:0]         r_data,
    output wire                 full
);

    localparam integer DEPTH    = (1 << W);
    localparam integer ADDR_W   = (W < 1) ? 1 : W;
    localparam integer NUM_32B  = (B + 31) / 32;
    localparam integer PAD_B    = NUM_32B * 32;

    reg  [ADDR_W-1:0] wr_ptr;
    reg  [ADDR_W-1:0] rd_ptr;
    reg  [ADDR_W:0]   fifo_cnt;

    reg               shadow_valid;
    reg  [PAD_B-1:0]  shadow_wdata;
    reg  [PAD_B-1:0]  r_data_reg;

    reg               mem_men;
    reg               mem_wen;
    reg               mem_ren;
    reg  [ADDR_W-1:0] mem_addr;
    reg  [PAD_B-1:0]  mem_wdata;

    wire [31:0]       dout_s [0:NUM_32B-1];
    wire [PAD_B-1:0]  mem_rdata;

    wire rd_fire = rd && (fifo_cnt != 0);
    wire wr_block_hazard = rd_fire && (fifo_cnt > 1) && shadow_valid;
    wire wr_fire = wr && (fifo_cnt != DEPTH) && !wr_block_hazard;
    wire rd_use_shadow = rd_fire && shadow_valid && (fifo_cnt == 1);

    genvar i;
    generate
        for (i = 0; i < NUM_32B; i = i + 1) begin : GEN_FIFO_MEM
            wire [31:0] din_s = mem_wdata[32*i +: 32];

            RM_IHPSG13_1P_512x32_c2_bm_bist u_sram (
                .A_CLK(clk),
                .A_MEN(mem_men),
                .A_WEN(mem_wen),
                .A_REN(mem_ren),
                .A_ADDR({{(9-ADDR_W){1'b0}}, mem_addr}),
                .A_DIN(din_s),
                .A_DLY(1'b0),
                .A_DOUT(dout_s[i]),
                .A_BM(32'hFFFF_FFFF),
                .A_BIST_CLK(1'b0),
                .A_BIST_EN(1'b0),
                .A_BIST_MEN(1'b0),
                .A_BIST_WEN(1'b0),
                .A_BIST_REN(1'b0),
                .A_BIST_ADDR(9'b0),
                .A_BIST_DIN(32'b0),
                .A_BIST_BM(32'b0)
            );

            assign mem_rdata[32*i +: 32] = dout_s[i];
        end
    endgenerate

    always @(*) begin
        mem_men   = 1'b0;
        mem_wen   = 1'b0;
        mem_ren   = 1'b0;
        mem_addr  = {ADDR_W{1'b0}};
            mem_wdata = {PAD_B{1'b0}};

        if (rd_fire && !rd_use_shadow) begin
            mem_men  = 1'b1;
            mem_ren  = 1'b1;
            mem_addr = rd_ptr;
        end else if (wr_fire && !shadow_valid) begin
            mem_men   = 1'b1;
            mem_wen   = 1'b1;
            mem_addr  = wr_ptr;
            mem_wdata = {{(PAD_B-B){1'b0}}, w_data};
        end else if (wr_fire && shadow_valid && !rd_fire) begin
            mem_men   = 1'b1;
            mem_wen   = 1'b1;
            mem_addr  = wr_ptr;
            mem_wdata = shadow_wdata;
        end
    end

    always @(posedge clk) begin
        reg [ADDR_W:0] fifo_cnt_n;
        reg [ADDR_W-1:0] wr_ptr_n;
        reg [ADDR_W-1:0] rd_ptr_n;
        reg shadow_valid_n;
        reg [PAD_B-1:0] shadow_wdata_n;

        if (!rst_n) begin
            wr_ptr       <= {ADDR_W{1'b0}};
            rd_ptr       <= {ADDR_W{1'b0}};
            fifo_cnt     <= {(ADDR_W+1){1'b0}};
            shadow_valid <= 1'b0;
            shadow_wdata <= {PAD_B{1'b0}};
            r_data_reg   <= {PAD_B{1'b0}};
        end else begin
            fifo_cnt_n = fifo_cnt;
            wr_ptr_n = wr_ptr;
            rd_ptr_n = rd_ptr;
            shadow_valid_n = shadow_valid;
            shadow_wdata_n = shadow_wdata;

            if (rd_use_shadow) begin
                r_data_reg <= shadow_wdata;
            end else if (rd_fire) begin
                r_data_reg <= mem_rdata;
            end

            if (rd_fire && !rd_use_shadow) begin
                rd_ptr_n   = rd_ptr + 1'b1;
                fifo_cnt_n = fifo_cnt_n - 1'b1;
            end else if (rd_use_shadow) begin
                shadow_valid_n = 1'b0;
                fifo_cnt_n     = fifo_cnt_n - 1'b1;
            end

            if (wr_fire) begin
                if (rd_fire && !rd_use_shadow && !shadow_valid) begin
                    shadow_valid_n = 1'b1;
                    shadow_wdata_n = {{(PAD_B-B){1'b0}}, w_data};
                    fifo_cnt_n     = fifo_cnt_n + 1'b1;
                end else if (rd_use_shadow) begin
                    shadow_valid_n = 1'b1;
                    shadow_wdata_n = {{(PAD_B-B){1'b0}}, w_data};
                    fifo_cnt_n     = fifo_cnt_n + 1'b1;
                end else if (!shadow_valid) begin
                    wr_ptr_n   = wr_ptr + 1'b1;
                    fifo_cnt_n = fifo_cnt_n + 1'b1;
                end else if (!rd_fire) begin
                    wr_ptr_n       = wr_ptr + 1'b1;
                    shadow_valid_n = 1'b1;
                    shadow_wdata_n = {{(PAD_B-B){1'b0}}, w_data};
                end
            end

            wr_ptr <= wr_ptr_n;
            rd_ptr <= rd_ptr_n;
            fifo_cnt <= fifo_cnt_n;
            shadow_valid <= shadow_valid_n;
            shadow_wdata <= shadow_wdata_n;
        end
    end

    assign r_data = r_data_reg[B-1:0];
    assign empty  = (fifo_cnt == 0);
    assign full   = (fifo_cnt == DEPTH) || wr_block_hazard;

endmodule
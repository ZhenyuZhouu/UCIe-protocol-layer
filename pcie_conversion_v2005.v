module pcie_conversion (
	clk,
	rst_n,
	engine_enable,
	raw_flit,
	raw_tlp,
	converted_flit,
	converted_tlp,
	converted_tlp_eop
);
	reg _sv2v_0;
	parameter FLIT_WIDTH = 256;
	parameter MAX_OUTSTANDING_TLPs = 6;
	input clk;
	input rst_n;
	input engine_enable;
	input wire [308:0] raw_flit;
	input wire [315:0] raw_tlp;
	output reg [308:0] converted_flit;
	output reg [315:0] converted_tlp;
	output reg converted_tlp_eop;
	reg [(MAX_OUTSTANDING_TLPs * 49) - 1:0] outstanding_tlps = {MAX_OUTSTANDING_TLPs {49'b0000000000000000000000000000000000000000000000000}};
	wire rx_tlp_fifo_full;
	wire rx_tlp_fifo_empty;
	wire rx_flit_fifo_full;
	wire rx_flit_fifo_empty;
	wire [31:0] clk_cnt;
	wire [5:0] outstanding_cnt;
	wire [5:0] outstanding_ptr;
	reg req_add_outstanding;
	reg [48:0] req_add_data;
	reg req_remove_outstanding;
	reg [15:0] req_remove_tag;
	reg [15:0] total_byte;
	reg [15:0] total_flit;
	reg [15:0] flit_idx;
	always @(*) begin
		if (_sv2v_0)
			;
		total_byte = ((raw_tlp[54-:5] == 5'b00010) || (raw_tlp[54-:5] == 5'b00011) ? (raw_tlp[49-:10] * 4) + 16 : (raw_tlp[49-:10] * 4) + 12);
		total_flit = ((total_byte + (FLIT_WIDTH / 8)) - 1) / (FLIT_WIDTH / 8);
	end
	localparam signed [31:0] FIFO_W = 316;
	always @(posedge clk or negedge rst_n)
		if (!rst_n) begin
			flit_idx <= 1'sb0;
			req_add_outstanding <= 1'b0;
			req_add_data <= 1'sb0;
			converted_flit <= 1'sb0;
		end
		else if (engine_enable) begin
			req_add_outstanding <= 1'b0;
			if (total_flit == 1)
				converted_flit[46-:3] <= 3'b011;
			else if (flit_idx == 0)
				converted_flit[46-:3] <= 3'b001;
			else if (flit_idx == (total_flit - 1))
				converted_flit[46-:3] <= 3'b010;
			else
				converted_flit[46-:3] <= 3'b000;
			if (flit_idx >= (total_flit - 1))
				flit_idx <= 0;
			else
				flit_idx <= flit_idx + 1;
			converted_flit[52-:3] <= 3'b001;
			converted_flit[49-:3] <= 3'b000;
			converted_flit[308-:256] <= raw_tlp[315-:256];
			converted_flit[33] <= 1'b1;
			converted_flit[31-:32] <= raw_tlp[31-:32];
		end
		else
			converted_flit[33] <= 1'b0;
	reg rx_state;
	reg [15:0] total_tlp;
	reg [15:0] remain_tlp;
	always @(*) begin
		if (_sv2v_0)
			;
		if (raw_flit[46-:3] == 5'b00011)
			total_tlp = ((raw_flit[43-:10] * 4) + 16) / 32;
		else
			total_tlp = ((raw_flit[43-:10] * 4) + 12) / 32;
	end
	always @(posedge clk or negedge rst_n)
		if (~rst_n) begin
			req_remove_outstanding <= 1'b0;
			req_remove_tag <= 1'sb0;
			converted_tlp <= 1'sb0;
			converted_tlp_eop <= 1'sb0;
			rx_state <= 1'd0;
			remain_tlp <= 0;
		end
		else if (engine_enable) begin
			req_remove_outstanding <= 1'b0;
			converted_tlp[33] <= 1'b0;
			converted_tlp_eop <= 1'b0;
			converted_tlp[31-:32] <= raw_flit[31-:32];
			if (rx_state == 1'd0) begin
				converted_tlp[49-:10] <= raw_flit[150:141];
				converted_tlp[54-:5] <= raw_flit[140:136];
				converted_tlp[39-:6] <= raw_flit[155:151];
				if (total_tlp <= 1) begin
					converted_tlp_eop <= 1'b1;
					rx_state <= 1'd0;
					converted_tlp[315-:256] <= raw_flit[308-:256];
					converted_tlp[33] <= 1'b1;
				end
				else begin
					remain_tlp <= total_tlp;
					converted_tlp_eop <= 1'b0;
					rx_state <= 1'd1;
					converted_tlp[315-:256] <= raw_flit[308-:256];
					converted_tlp[33] <= 1'b1;
				end
			end
			else begin
				converted_tlp[59-:26] <= converted_tlp[59-:26];
				remain_tlp <= remain_tlp - 1;
				if (remain_tlp == 0) begin
					converted_tlp_eop <= 1'b1;
					rx_state <= 1'd0;
				end
				else begin
					converted_tlp_eop <= 1'b0;
					rx_state <= 1'd1;
				end
			end
		end
	initial _sv2v_0 = 0;
endmodule

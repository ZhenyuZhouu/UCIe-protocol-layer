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
	input wire [276:0] raw_flit;
	input wire [283:0] raw_tlp;
	output reg [276:0] converted_flit;
	output reg [283:0] converted_tlp;
	output reg converted_tlp_eop;
	reg [(MAX_OUTSTANDING_TLPs * 17) - 1:0] outstanding_tlps = {MAX_OUTSTANDING_TLPs {17'b00000000000000000}};
	wire rx_tlp_fifo_full;
	wire rx_tlp_fifo_empty;
	wire rx_flit_fifo_full;
	wire rx_flit_fifo_empty;
	wire [31:0] clk_cnt;
	wire [5:0] outstanding_cnt;
	wire [5:0] outstanding_ptr;
	reg req_add_outstanding;
	reg [16:0] req_add_data;
	reg req_remove_outstanding;
	reg [15:0] req_remove_tag;
	reg [15:0] total_byte;
	reg [15:0] total_flit;
	reg [15:0] flit_idx;
	always @(*) begin
		if (_sv2v_0)
			;
		total_byte = ((raw_tlp[22-:5] == 5'b00010) || (raw_tlp[22-:5] == 5'b00011) ? (raw_tlp[17-:10] * 4) + 16 : (raw_tlp[17-:10] * 4) + 12);
		total_flit = ((total_byte + (FLIT_WIDTH / 8)) - 1) / (FLIT_WIDTH / 8);
	end
	localparam signed [31:0] FIFO_W = 284;
	always @(posedge clk)
		if (!rst_n) begin
			flit_idx <= 1'sb0;
			req_add_outstanding <= 1'b0;
			req_add_data <= 1'sb0;
			converted_flit <= 1'sb0;
		end
		else if (engine_enable) begin
			req_add_outstanding <= 1'b0;
			if (total_flit == 1)
				converted_flit[14-:3] <= 3'b011;
			else if (flit_idx == 0)
				converted_flit[14-:3] <= 3'b001;
			else if (flit_idx == (total_flit - 1))
				converted_flit[14-:3] <= 3'b010;
			else
				converted_flit[14-:3] <= 3'b000;
			if (flit_idx >= (total_flit - 1))
				flit_idx <= 0;
			else
				flit_idx <= flit_idx + 1;
			converted_flit[20-:3] <= 3'b001;
			converted_flit[17-:3] <= 3'b000;
			converted_flit[276-:256] <= raw_tlp[283-:256];
			converted_flit[1] <= 1'b1;
		end
		else
			converted_flit[1] <= 1'b0;
	reg rx_state;
	reg [15:0] total_tlp;
	reg [15:0] remain_tlp;
	always @(*) begin
		if (_sv2v_0)
			;
		if (raw_flit[14-:3] == 5'b00011)
			total_tlp = ((raw_flit[11-:10] * 4) + 16) / 32;
		else
			total_tlp = ((raw_flit[11-:10] * 4) + 12) / 32;
	end
	always @(posedge clk)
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
			converted_tlp[1] <= 1'b0;
			converted_tlp_eop <= 1'b0;
			if (rx_state == 1'd0) begin
				converted_tlp[17-:10] <= raw_flit[118:109];
				converted_tlp[22-:5] <= raw_flit[108:104];
				converted_tlp[7-:6] <= raw_flit[123:119];
				if (total_tlp <= 1) begin
					converted_tlp_eop <= 1'b1;
					rx_state <= 1'd0;
					converted_tlp[283-:256] <= raw_flit[276-:256];
					converted_tlp[1] <= 1'b1;
				end
				else begin
					remain_tlp <= total_tlp;
					converted_tlp_eop <= 1'b0;
					rx_state <= 1'd1;
					converted_tlp[283-:256] <= raw_flit[276-:256];
					converted_tlp[1] <= 1'b1;
				end
			end
			else begin
				converted_tlp[27-:26] <= converted_tlp[27-:26];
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
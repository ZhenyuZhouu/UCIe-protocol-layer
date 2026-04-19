module pcie_protocol_engine (
	engine_enable,
	clk,
	rst_n,
	tlp_rx_pld,
	tlp_rx_header,
	tlp_rx_valid,
	tlp_rx_done,
	tlp_tx_eop,
	tlp_tx_pld,
	tlp_tx_header,
	tlp_tx_valid,
	tlp_tx_done,
	fdi_tx_header,
	fdi_tx_pld,
	fdi_tx_valid,
	fdi_tx_done,
	fdi_rx_header,
	fdi_rx_pld,
	fdi_rx_done,
	fdi_rx_valid
);
	reg _sv2v_0;
	parameter FLIT_WIDTH = 256;
	parameter MAX_OUTSTANDING_TLPs = 6;
	input wire engine_enable;
	input wire clk;
	input wire rst_n;
	input wire [255:0] tlp_rx_pld;
	input wire [25:0] tlp_rx_header;
	input wire tlp_rx_valid;
	output reg tlp_rx_done;
	output wire tlp_tx_eop;
	output reg [255:0] tlp_tx_pld;
	output reg [25:0] tlp_tx_header;
	input wire tlp_tx_valid;
	output reg tlp_tx_done;
	output reg [18:0] fdi_tx_header;
	output reg [FLIT_WIDTH - 1:0] fdi_tx_pld;
	input wire fdi_tx_valid;
	output reg fdi_tx_done;
	input wire [18:0] fdi_rx_header;
	input wire [FLIT_WIDTH - 1:0] fdi_rx_pld;
	output reg fdi_rx_done;
	input wire fdi_rx_valid;
	wire rx_tlp_fifo_full;
	wire rx_tlp_fifo_empty;
	wire rx_flit_fifo_full;
	wire rx_flit_fifo_empty;
	reg [31:0] clk_cnt;
	reg [315:0] tlp_reg_in;
	wire [315:0] tlp_reg_out;
	wire [315:0] current_tlp;
	wire [315:0] converted_tlp;
	reg [308:0] flit_reg_in;
	wire [308:0] flit_reg_out;
	wire [308:0] current_flit;
	wire [308:0] converted_flit;
	always @(posedge clk or negedge rst_n)
		if (!rst_n)
			clk_cnt <= 0;
		else
			clk_cnt <= clk_cnt + 1;
	function automatic [255:0] sv2v_cast_256;
		input reg [255:0] inp;
		sv2v_cast_256 = inp;
	endfunction
	always @(*) begin
		if (_sv2v_0)
			;
		tlp_reg_in = {tlp_rx_pld, tlp_rx_header, 1'b0, tlp_rx_valid, clk_cnt};
		flit_reg_in = {sv2v_cast_256(fdi_rx_pld), fdi_rx_header, 1'b0, fdi_rx_valid, clk_cnt};
		tlp_rx_done = !rx_tlp_fifo_full;
		fdi_rx_done = !rx_flit_fifo_full;
	end
	localparam signed [31:0] FIFO_W = 316;
	FIFO #(
		.B(FIFO_W),
		.W(8)
	) FIFO_inst1(
		.clk(clk),
		.rst_n(rst_n),
		.wr(tlp_rx_valid),
		.rd(engine_enable && !rx_tlp_fifo_empty),
		.w_data(tlp_reg_in),
		.full(rx_tlp_fifo_full),
		.empty(rx_tlp_fifo_empty),
		.r_data(tlp_reg_out)
	);
	FIFO #(
		.B(309),
		.W(8)
	) FIFO_inst2(
		.clk(clk),
		.rst_n(rst_n),
		.wr(fdi_rx_valid),
		.rd(engine_enable && !rx_flit_fifo_empty),
		.w_data(flit_reg_in),
		.full(rx_flit_fifo_full),
		.empty(rx_flit_fifo_empty),
		.r_data(flit_reg_out)
	);
	pcie_conversion #(
		.FLIT_WIDTH(FLIT_WIDTH),
		.MAX_OUTSTANDING_TLPs(MAX_OUTSTANDING_TLPs)
	) PCIe_conversion_instan(
		.clk(clk),
		.rst_n(rst_n),
		.converted_flit(converted_flit),
		.engine_enable(engine_enable),
		.converted_tlp(converted_tlp),
		.raw_flit(flit_reg_out),
		.raw_tlp(tlp_reg_out),
		.converted_tlp_eop(tlp_tx_eop)
	);
	always @(posedge clk or negedge rst_n)
		if (!rst_n) begin
			fdi_tx_done <= 1'b0;
			fdi_tx_header <= 1'sb0;
			fdi_tx_pld <= 1'sb0;
		end
		else if (engine_enable) begin
			if (converted_flit[33] && !rx_tlp_fifo_empty) begin
				fdi_tx_header <= converted_flit[52-:19];
				fdi_tx_pld <= converted_flit[308-:256];
				fdi_tx_done <= 1'b1;
			end
			else
				fdi_tx_done <= 1'b0;
		end
	always @(posedge clk or negedge rst_n)
		if (!rst_n) begin
			tlp_tx_done <= 1'b0;
			tlp_tx_header <= 1'sb0;
			tlp_tx_pld <= 1'sb0;
		end
		else if (engine_enable) begin
			if (converted_tlp[33] && !rx_flit_fifo_empty) begin
				tlp_tx_header <= converted_tlp[59-:26];
				tlp_tx_pld <= converted_tlp[315-:256];
				tlp_tx_done <= 1'b1;
			end
			else
				tlp_tx_done <= 1'b0;
		end
	initial _sv2v_0 = 0;
endmodule

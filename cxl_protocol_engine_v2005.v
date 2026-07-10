module cxl_protocol_engine (
	engine_enable,
	clk,
	rst_n,
	fdi_rx_pld,
	fdi_rx_header,
	fdi_rx_valid,
	fdi_rx_done,
	fdi_tx_pld,
	fdi_tx_header,
	fdi_tx_done,
	fdi_tx_valid,
	cxl_io_rx_pld,
	cxl_io_rx_header,
	cxl_io_rx_valid,
	cxl_io_rx_done,
	cxl_io_tx_pld,
	cxl_io_tx_header,
	cxl_io_tx_done,
	cxl_io_tx_valid,
	cxl_cache_rx_pld,
	cxl_cache_rx_header,
	cxl_cache_rx_valid,
	cxl_cache_rx_done,
	cxl_cache_tx_pld,
	cxl_cache_tx_header,
	cxl_cache_tx_done,
	cxl_cache_tx_valid,
	cxl_mem_rx_pld,
	cxl_mem_rx_header,
	cxl_mem_rx_valid,
	cxl_mem_rx_done,
	cxl_mem_tx_pld,
	cxl_mem_tx_header,
	cxl_mem_tx_done,
	cxl_mem_tx_valid
);
	parameter FLIT_WIDTH = 256;
	parameter MAX_OUTSTANDING_TLPs = 32;
	input wire engine_enable;
	input wire clk;
	input wire rst_n;
	input wire [FLIT_WIDTH - 1:0] fdi_rx_pld;
	input wire [18:0] fdi_rx_header;
	input wire fdi_rx_valid;
	output reg fdi_rx_done;
	output reg [FLIT_WIDTH - 1:0] fdi_tx_pld;
	output reg [18:0] fdi_tx_header;
	output reg fdi_tx_done;
	input wire fdi_tx_valid;
	input wire [255:0] cxl_io_rx_pld;
	input wire [25:0] cxl_io_rx_header;
	input wire cxl_io_rx_valid;
	output wire cxl_io_rx_done;
	output reg [255:0] cxl_io_tx_pld;
	output reg [25:0] cxl_io_tx_header;
	output reg cxl_io_tx_done;
	input wire cxl_io_tx_valid;
	input wire [511:0] cxl_cache_rx_pld;
	input wire [112:0] cxl_cache_rx_header;
	input wire cxl_cache_rx_valid;
	output wire cxl_cache_rx_done;
	output reg [511:0] cxl_cache_tx_pld;
	output reg [112:0] cxl_cache_tx_header;
	output reg cxl_cache_tx_done;
	input wire cxl_cache_tx_valid;
	input wire [511:0] cxl_mem_rx_pld;
	input wire [97:0] cxl_mem_rx_header;
	input wire cxl_mem_rx_valid;
	output wire cxl_mem_rx_done;
	output reg [511:0] cxl_mem_tx_pld;
	output reg [97:0] cxl_mem_tx_header;
	output reg cxl_mem_tx_done;
	input wire cxl_mem_tx_valid;
	wire [283:0] cxl_io_fifo_out;
	wire [625:0] cxl_cache_fifo_out;
	wire [610:0] cxl_mem_fifo_out;
	reg cxl_io_pop;
	reg cxl_cache_pop;
	reg cxl_mem_pop;
	wire cxl_io_empty;
	wire cxl_cache_empty;
	wire cxl_mem_empty;
	wire cxl_io_full;
	wire cxl_cache_full;
	wire cxl_mem_full;
	reg [7:0] tx_rr_cnt;
	reg [1023:0] tx_shifter;
	wire [15:0] tx_flit_cnt;
	reg [15:0] tx_current_idx;
	reg io_conversion_ena;
	reg [276:0] flit_rx_reg;
	wire [276:0] converted_cxl_io;
	wire [283:0] converted_tlp;
	reg [1:0] tx_state;
	reg [1:0] rx_state;
	reg [255:0] rx_temp_buffer;
	reg [255:0] rx_second_buffer;
	reg rx_second_flit_ready;
	reg [18:0] rx_temp_header;
	bram2FIFO #(
		.B(284),
		.W(3)
	) tx_fifo_io(
		.clk(clk),
		.rst_n(rst_n),
		.wr(cxl_io_rx_valid),
		.rd(cxl_io_pop),
		.w_data({cxl_io_rx_pld, cxl_io_rx_header, 1'b0, cxl_io_rx_valid}),
		.empty(cxl_io_empty),
		.r_data(cxl_io_fifo_out),
		.full(cxl_io_full)
	);
	bram2FIFO #(
		.B(626),
		.W(3)
	) tx_fifo_cache(
		.clk(clk),
		.rst_n(rst_n),
		.wr(cxl_cache_rx_valid),
		.rd(cxl_cache_pop),
		.w_data({cxl_cache_rx_pld, cxl_cache_rx_header, cxl_cache_rx_valid}),
		.empty(cxl_cache_empty),
		.r_data(cxl_cache_fifo_out),
		.full(cxl_cache_full)
	);
	bram2FIFO #(
		.B(611),
		.W(3)
	) tx_fifo_mem(
		.clk(clk),
		.rst_n(rst_n),
		.wr(cxl_mem_rx_valid),
		.rd(cxl_mem_pop),
		.w_data({cxl_mem_rx_pld, cxl_mem_rx_header, cxl_mem_rx_valid}),
		.empty(cxl_mem_empty),
		.r_data(cxl_mem_fifo_out),
		.full(cxl_mem_full)
	);
	assign cxl_io_rx_done = !cxl_io_full;
	assign cxl_cache_rx_done = !cxl_cache_full;
	assign cxl_mem_rx_done = !cxl_mem_full;
	pcie_conversion #(
		.FLIT_WIDTH(FLIT_WIDTH),
		.MAX_OUTSTANDING_TLPs(MAX_OUTSTANDING_TLPs)
	) PCIe_conversion_instan(
		.clk(clk),
		.rst_n(rst_n),
		.converted_flit(converted_cxl_io),
		.engine_enable(io_conversion_ena && engine_enable),
		.converted_tlp(converted_tlp),
		.raw_flit(flit_rx_reg),
		.raw_tlp(cxl_io_fifo_out)
	);
	always @(posedge clk)
		if (!rst_n) begin
			tx_state <= 2'b00;
			tx_rr_cnt <= 0;
			fdi_tx_done <= 0;
			cxl_io_pop <= 0;
			cxl_cache_pop <= 0;
			cxl_mem_pop <= 0;
			tx_current_idx <= 0;
			io_conversion_ena <= 0;
			tx_shifter <= 0;
			fdi_tx_pld <= 0;
			fdi_tx_header <= 0;
		end
		else if (engine_enable) begin
			cxl_io_pop <= 0;
			cxl_cache_pop <= 0;
			cxl_mem_pop <= 0;
			fdi_tx_done <= 0;
			case (tx_state)
				2'b00: begin
					tx_current_idx <= 0;
					tx_rr_cnt <= tx_rr_cnt + 1;
					case (tx_rr_cnt[1:0])
						2'b00:
							if (!cxl_io_empty) begin
								tx_state <= 2'b01;
								io_conversion_ena <= 1'b1;
								tx_shifter <= cxl_io_fifo_out[283-:256];
							end
							else if (!cxl_mem_empty) begin
								tx_state <= 2'b11;
								tx_shifter <= cxl_mem_fifo_out[610-:512];
							end
							else if (!cxl_cache_empty) begin
								tx_state <= 2'b10;
								tx_shifter <= cxl_cache_fifo_out[625-:512];
							end
						2'b01:
							if (!cxl_mem_empty) begin
								tx_state <= 2'b11;
								tx_shifter <= cxl_mem_fifo_out[610-:512];
							end
							else if (!cxl_cache_empty) begin
								tx_state <= 2'b10;
								tx_shifter <= cxl_cache_fifo_out[625-:512];
							end
							else if (!cxl_io_empty) begin
								tx_state <= 2'b01;
								tx_shifter <= cxl_io_fifo_out[283-:256];
								io_conversion_ena <= 1'b1;
							end
						2'b10:
							if (!cxl_cache_empty) begin
								tx_state <= 2'b10;
								tx_shifter <= cxl_cache_fifo_out[625-:512];
							end
							else if (!cxl_io_empty) begin
								tx_state <= 2'b01;
								tx_shifter <= cxl_io_fifo_out[283-:256];
								io_conversion_ena <= 1'b1;
							end
							else if (!cxl_mem_empty) begin
								tx_state <= 2'b11;
								tx_shifter <= cxl_mem_fifo_out[610-:512];
							end
						default:
							if (!cxl_io_empty) begin
								tx_state <= 2'b01;
								tx_shifter <= cxl_io_fifo_out[283-:256];
								io_conversion_ena <= 1'b1;
							end
							else if (!cxl_mem_empty) begin
								tx_state <= 2'b11;
								tx_shifter <= cxl_mem_fifo_out[610-:512];
							end
							else if (!cxl_cache_empty) begin
								tx_state <= 2'b10;
								tx_shifter <= cxl_cache_fifo_out[625-:512];
							end
					endcase
				end
				2'b01: begin
					fdi_tx_done <= 1;
					fdi_tx_pld <= converted_cxl_io[276-:256];
					fdi_tx_header <= converted_cxl_io[20-:19];
					if (fdi_tx_valid) begin
						cxl_io_pop <= 1;
						tx_state <= 2'b00;
					end
				end
				2'b10: begin
					fdi_tx_done <= 1;
					fdi_tx_header <= cxl_cache_fifo_out[113-:113];
					if (tx_current_idx == 0) begin
						fdi_tx_pld <= tx_shifter[255:0];
						if (fdi_tx_valid)
							tx_current_idx <= 1;
					end
					else begin
						fdi_tx_pld <= tx_shifter[511:256];
						if (fdi_tx_valid) begin
							cxl_cache_pop <= 1;
							tx_state <= 2'b00;
						end
					end
				end
				2'b11: begin
					fdi_tx_done <= 1;
					fdi_tx_header <= cxl_mem_fifo_out[98-:98];
					if (tx_current_idx == 0) begin
						fdi_tx_pld <= tx_shifter[255:0];
						if (fdi_tx_valid)
							tx_current_idx <= 1;
					end
					else begin
						fdi_tx_pld <= tx_shifter[511:256];
						if (fdi_tx_valid) begin
							cxl_mem_pop <= 1;
							tx_state <= 2'b00;
						end
					end
				end
			endcase
		end
	always @(posedge clk)
		if (!rst_n) begin
			rx_state <= 2'b00;
			fdi_rx_done <= 0;
			cxl_io_tx_done <= 0;
			cxl_cache_tx_done <= 0;
			cxl_mem_tx_done <= 0;
			rx_temp_buffer <= 0;
			rx_second_buffer <= 0;
			rx_second_flit_ready <= 1'b0;
			rx_temp_header <= 0;
			flit_rx_reg <= 0;
			cxl_io_tx_pld <= 0;
			cxl_io_tx_header <= 0;
			cxl_cache_tx_pld <= 0;
			cxl_cache_tx_header <= 0;
			cxl_mem_tx_pld <= 0;
			cxl_mem_tx_header <= 0;
		end
		else if (engine_enable) begin
			cxl_io_tx_done <= 0;
			cxl_cache_tx_done <= 0;
			cxl_mem_tx_done <= 0;
			fdi_rx_done <= 1'b0;
			case (rx_state)
				2'b00: begin
					fdi_rx_done <= 1'b1;
					rx_second_flit_ready <= 1'b0;
					if (fdi_rx_valid)
						case (fdi_rx_header[18-:3])
							3'b100: begin
								flit_rx_reg[276-:256] <= fdi_rx_pld;
								flit_rx_reg[20-:19] <= fdi_rx_header;
								rx_state <= 2'b11;
							end
							3'b010: begin
								rx_temp_buffer <= fdi_rx_pld;
								rx_temp_header <= fdi_rx_header;
								rx_state <= 2'b01;
							end
							3'b011: begin
								rx_temp_buffer <= fdi_rx_pld;
								rx_temp_header <= fdi_rx_header;
								rx_state <= 2'b10;
							end
							default:
								;
						endcase
				end
				2'b11: begin
					cxl_io_tx_pld <= converted_tlp[283-:256];
					cxl_io_tx_header <= converted_tlp[27-:26];
					cxl_io_tx_done <= 1'b1;
					if (cxl_io_tx_valid)
						rx_state <= 2'b00;
				end
				2'b01:
					if (!rx_second_flit_ready) begin
						fdi_rx_done <= 1'b1;
						if (fdi_rx_valid) begin
							rx_second_buffer <= fdi_rx_pld;
							rx_second_flit_ready <= 1'b1;
						end
					end
					else begin
						cxl_cache_tx_pld <= {rx_second_buffer, rx_temp_buffer};
						cxl_cache_tx_header <= rx_temp_header;
						cxl_cache_tx_done <= 1'b1;
						if (cxl_cache_tx_valid) begin
							rx_state <= 2'b00;
							rx_second_flit_ready <= 1'b0;
						end
					end
				2'b10:
					if (!rx_second_flit_ready) begin
						fdi_rx_done <= 1'b1;
						if (fdi_rx_valid) begin
							rx_second_buffer <= fdi_rx_pld;
							rx_second_flit_ready <= 1'b1;
						end
					end
					else begin
						cxl_mem_tx_pld <= {rx_second_buffer, rx_temp_buffer};
						cxl_mem_tx_header <= rx_temp_header;
						cxl_mem_tx_done <= 1'b1;
						if (cxl_mem_tx_valid) begin
							rx_state <= 2'b00;
							rx_second_flit_ready <= 1'b0;
						end
					end
			endcase
		end
endmodule
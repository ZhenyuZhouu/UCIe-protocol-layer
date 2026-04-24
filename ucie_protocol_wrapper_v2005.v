module ucie_protocol_wrapper (
	clk,
	rst_n,
	engine_enable,
	ul_rx_header,
	ul_rx_pld,
	ul_rx_valid,
	ul_rx_done,
	ul_tx_header,
	ul_tx_pld,
	ul_tx_done,
	ul_tx_valid,
	fdi_rx_header,
	fdi_rx_pld,
	fdi_rx_valid,
	fdi_rx_done,
	fdi_tx_header,
	fdi_tx_pld,
	fdi_tx_done,
	fdi_tx_valid
);
	reg _sv2v_0;
	parameter NUM_PROTOCOLS = 4;
	parameter FLIT_WIDTH = 256;
	parameter MAX_OUTSTANDING_TLPs = 6;
	input clk;
	input rst_n;
	input engine_enable;
	localparam signed [31:0] ucie_pkg_MAX_UL_HEADER_WIDTH = 1024;
	input wire [1026:0] ul_rx_header;
	input wire [1023:0] ul_rx_pld;
	input wire ul_rx_valid;
	output reg ul_rx_done;
	output reg [1026:0] ul_tx_header;
	output reg [1023:0] ul_tx_pld;
	output reg ul_tx_done;
	input wire ul_tx_valid;
	input wire [18:0] fdi_rx_header;
	input wire [1023:0] fdi_rx_pld;
	input wire fdi_rx_valid;
	output reg fdi_rx_done;
	output reg [18:0] fdi_tx_header;
	output reg [1023:0] fdi_tx_pld;
	output reg fdi_tx_done;
	input wire fdi_tx_valid;
	wire fdi_to_pcie_valid;
	wire fdi_to_cxl_valid;
	wire [FLIT_WIDTH - 1:0] fdi_to_pcie_pld;
	wire [FLIT_WIDTH - 1:0] fdi_to_cxl_pld;
	wire [18:0] fdi_to_pcie_header;
	wire [18:0] fdi_to_cxl_header;
	wire fdi_to_pcie_done;
	wire fdi_to_cxl_done;
	wire [18:0] pcie_to_fdi_header;
	wire [18:0] cxl_to_fdi_header;
	wire [FLIT_WIDTH - 1:0] pcie_to_fdi_pld;
	wire [FLIT_WIDTH - 1:0] cxl_to_fdi_pld;
	wire pcie_to_fdi_done;
	wire cxl_to_fdi_done;
	reg pcie_to_fdi_valid;
	reg cxl_to_fdi_valid;
	reg fdi_tx_rr_cnt;
	reg cxl_fdi_tx_half_sent;
	reg [2:0] current_fdi_tx_state;
	reg [2:0] next_fdi_tx_state;
	reg i_pcie_rx_valid;
	reg i_cxl_io_rx_valid;
	reg i_cxl_mem_rx_valid;
	reg i_cxl_cache_rx_valid;
	reg [25:0] i_pcie_rx_header;
	reg [25:0] i_cxl_io_rx_header;
	reg [112:0] i_cxl_cache_rx_header;
	reg [97:0] i_cxl_mem_rx_header;
	reg [255:0] i_pcie_rx_pld;
	reg [255:0] i_cxl_io_rx_pld;
	reg [511:0] i_cxl_mem_rx_pld;
	reg [511:0] i_cxl_cache_rx_pld;
	wire i_pcie_rx_done;
	wire i_cxl_io_rx_done;
	wire i_cxl_cache_rx_done;
	wire i_cxl_mem_rx_done;
	reg [2:0] current_to_ul_state;
	reg [2:0] next_to_ul_state;
	reg [15:0] to_ul_rr_cnt;
	reg i_pcie_tx_valid;
	reg i_cxl_io_tx_valid;
	reg i_cxl_mem_tx_valid;
	reg i_cxl_cache_tx_valid;
	wire [25:0] i_pcie_tx_header;
	wire [25:0] i_cxl_io_tx_header;
	wire [112:0] i_cxl_cache_tx_header;
	wire [97:0] i_cxl_mem_tx_header;
	wire [255:0] i_pcie_tx_pld;
	wire [255:0] i_cxl_io_tx_pld;
	wire [511:0] i_cxl_mem_tx_pld;
	wire [511:0] i_cxl_cache_tx_pld;
	wire i_pcie_tx_done;
	wire i_cxl_io_tx_done;
	wire i_cxl_cache_tx_done;
	wire i_cxl_mem_tx_done;
	wire i_pcie_tx_eop;
	pcie_protocol_engine #(
		.FLIT_WIDTH(FLIT_WIDTH),
		.MAX_OUTSTANDING_TLPs(MAX_OUTSTANDING_TLPs)
	) pcie_instan(
		.engine_enable(engine_enable),
		.clk(clk),
		.rst_n(rst_n),
		.tlp_rx_pld(i_pcie_rx_pld),
		.tlp_rx_header(i_pcie_rx_header),
		.tlp_rx_valid(i_pcie_rx_valid),
		.tlp_rx_done(i_pcie_rx_done),
		.tlp_tx_pld(i_pcie_tx_pld),
		.tlp_tx_header(i_pcie_tx_header),
		.tlp_tx_valid(i_pcie_tx_valid),
		.tlp_tx_done(i_pcie_tx_done),
		.tlp_tx_eop(i_pcie_tx_eop),
		.fdi_tx_header(pcie_to_fdi_header),
		.fdi_tx_pld(pcie_to_fdi_pld),
		.fdi_tx_done(pcie_to_fdi_done),
		.fdi_tx_valid(pcie_to_fdi_valid),
		.fdi_rx_header(fdi_to_pcie_header),
		.fdi_rx_pld(fdi_to_pcie_pld),
		.fdi_rx_done(fdi_to_pcie_done),
		.fdi_rx_valid(fdi_to_pcie_valid)
	);
	cxl_protocol_engine #(.FLIT_WIDTH(256)) cxl_instan(
		.engine_enable(engine_enable),
		.clk(clk),
		.rst_n(rst_n),
		.fdi_rx_pld(fdi_to_cxl_pld),
		.fdi_rx_valid(fdi_to_cxl_valid),
		.fdi_rx_header(fdi_to_cxl_header),
		.fdi_rx_done(fdi_to_cxl_done),
		.fdi_tx_pld(cxl_to_fdi_pld),
		.fdi_tx_done(cxl_to_fdi_done),
		.fdi_tx_valid(cxl_to_fdi_valid),
		.fdi_tx_header(cxl_to_fdi_header),
		.cxl_io_rx_pld(i_cxl_io_rx_pld),
		.cxl_io_rx_header(i_cxl_io_rx_header),
		.cxl_io_rx_valid(i_cxl_io_rx_valid),
		.cxl_io_rx_done(i_cxl_io_rx_done),
		.cxl_io_tx_pld(i_cxl_io_tx_pld),
		.cxl_io_tx_header(i_cxl_io_tx_header),
		.cxl_io_tx_valid(i_cxl_io_tx_valid),
		.cxl_io_tx_done(i_cxl_io_tx_done),
		.cxl_mem_rx_pld(i_cxl_mem_rx_pld),
		.cxl_mem_rx_header(i_cxl_mem_rx_header),
		.cxl_mem_rx_valid(i_cxl_mem_rx_valid),
		.cxl_mem_rx_done(i_cxl_mem_rx_done),
		.cxl_mem_tx_pld(i_cxl_mem_tx_pld),
		.cxl_mem_tx_header(i_cxl_mem_tx_header),
		.cxl_mem_tx_valid(i_cxl_mem_tx_valid),
		.cxl_mem_tx_done(i_cxl_mem_tx_done),
		.cxl_cache_rx_pld(i_cxl_cache_rx_pld),
		.cxl_cache_rx_header(i_cxl_cache_rx_header),
		.cxl_cache_rx_valid(i_cxl_cache_rx_valid),
		.cxl_cache_rx_done(i_cxl_cache_rx_done),
		.cxl_cache_tx_pld(i_cxl_cache_tx_pld),
		.cxl_cache_tx_header(i_cxl_cache_tx_header),
		.cxl_cache_tx_valid(i_cxl_cache_tx_valid),
		.cxl_cache_tx_done(i_cxl_cache_tx_done)
	);
	assign fdi_to_pcie_valid = (fdi_rx_valid && (fdi_rx_header[18-:3] == 3'b001) ? 1'b1 : 1'b0);
	assign fdi_to_cxl_valid = (fdi_rx_valid && (fdi_rx_header[18-:3] != 3'b001) ? 1'b1 : 1'b0);
	assign fdi_to_pcie_pld = fdi_rx_pld[FLIT_WIDTH - 1:0];
	assign fdi_to_pcie_header = fdi_rx_header;
	assign fdi_to_cxl_pld = fdi_rx_pld[FLIT_WIDTH - 1:0];
	assign fdi_to_cxl_header = fdi_rx_header;
	always @(*) begin
		if (_sv2v_0)
			;
		fdi_rx_done = 1'b0;
		if (fdi_rx_valid) begin
			if (fdi_rx_header[18-:3] == 3'b001)
				fdi_rx_done = fdi_to_pcie_done;
			else
				fdi_rx_done = fdi_to_cxl_done;
		end
	end
	always @(posedge clk)
		if (!rst_n) begin
			current_fdi_tx_state <= 3'd0;
			fdi_tx_rr_cnt <= 1'b0;
			cxl_fdi_tx_half_sent <= 1'b0;
		end
		else begin
			current_fdi_tx_state <= next_fdi_tx_state;
			if (current_fdi_tx_state == 3'd0) begin
				fdi_tx_rr_cnt <= ~fdi_tx_rr_cnt;
				cxl_fdi_tx_half_sent <= 1'b0;
			end
			else if (((current_fdi_tx_state == 3'd1) && cxl_to_fdi_done) && fdi_tx_valid) begin
				if ((cxl_to_fdi_header[18-:3] == 3'b011) || (cxl_to_fdi_header[18-:3] == 3'b010))
					cxl_fdi_tx_half_sent <= ~cxl_fdi_tx_half_sent;
				else
					cxl_fdi_tx_half_sent <= 1'b0;
			end
			else if (current_fdi_tx_state != 3'd1)
				cxl_fdi_tx_half_sent <= 1'b0;
		end
	always @(*) begin
		if (_sv2v_0)
			;
		next_fdi_tx_state = current_fdi_tx_state;
		case (current_fdi_tx_state)
			3'd0:
				if (fdi_tx_rr_cnt == 1'b0) begin
					if (pcie_to_fdi_done)
						next_fdi_tx_state = 3'd2;
					else if (cxl_to_fdi_done)
						next_fdi_tx_state = 3'd1;
				end
				else if (cxl_to_fdi_done)
					next_fdi_tx_state = 3'd1;
				else if (pcie_to_fdi_done)
					next_fdi_tx_state = 3'd2;
			3'd2:
				if (pcie_to_fdi_done && fdi_tx_valid)
					next_fdi_tx_state = 3'd0;
			3'd1:
				if (cxl_to_fdi_done && fdi_tx_valid) begin
					if (cxl_to_fdi_header[18-:3] == 3'b100)
						next_fdi_tx_state = 3'd0;
					else if (((cxl_to_fdi_header[18-:3] == 3'b011) || (cxl_to_fdi_header[18-:3] == 3'b010)) && cxl_fdi_tx_half_sent)
						next_fdi_tx_state = 3'd0;
				end
			default: next_fdi_tx_state = 3'd0;
		endcase
	end
	always @(*) begin
		if (_sv2v_0)
			;
		fdi_tx_done = 1'b0;
		fdi_tx_pld = 1'sb0;
		fdi_tx_header = 1'sb0;
		pcie_to_fdi_valid = 1'b0;
		cxl_to_fdi_valid = 1'b0;
		case (current_fdi_tx_state)
			3'd2: begin
				fdi_tx_done = pcie_to_fdi_done;
				fdi_tx_pld = pcie_to_fdi_pld;
				fdi_tx_header = pcie_to_fdi_header;
				pcie_to_fdi_valid = fdi_tx_valid;
			end
			3'd1: begin
				fdi_tx_done = cxl_to_fdi_done;
				fdi_tx_pld = cxl_to_fdi_pld;
				fdi_tx_header = cxl_to_fdi_header;
				cxl_to_fdi_valid = fdi_tx_valid;
			end
		endcase
	end
	always @(*) begin
		if (_sv2v_0)
			;
		i_pcie_rx_valid = 1'b0;
		i_cxl_io_rx_valid = 1'b0;
		i_cxl_mem_rx_valid = 1'b0;
		i_cxl_cache_rx_valid = 1'b0;
		ul_rx_done = 1'b0;
		i_pcie_rx_pld = ul_rx_pld[255:0];
		i_cxl_io_rx_pld = ul_rx_pld[255:0];
		i_cxl_mem_rx_pld = ul_rx_pld[511:0];
		i_cxl_cache_rx_pld = ul_rx_pld[511:0];
		i_pcie_rx_header = ul_rx_header[1023-:ucie_pkg_MAX_UL_HEADER_WIDTH];
		i_cxl_io_rx_header = ul_rx_header[1023-:ucie_pkg_MAX_UL_HEADER_WIDTH];
		i_cxl_mem_rx_header = ul_rx_header[1023-:ucie_pkg_MAX_UL_HEADER_WIDTH];
		i_cxl_cache_rx_header = ul_rx_header[1023-:ucie_pkg_MAX_UL_HEADER_WIDTH];
		case (ul_rx_header[1026-:3])
			3'b001: begin
				ul_rx_done = i_pcie_rx_done;
				i_pcie_rx_valid = ul_rx_valid;
				i_pcie_rx_header[25-:3] = 3'b001;
				i_pcie_rx_pld = ul_rx_pld[255:0];
			end
			3'b100: begin
				ul_rx_done = i_cxl_io_rx_done;
				i_cxl_io_rx_valid = ul_rx_valid;
				i_cxl_io_rx_header[25-:3] = 3'b100;
				i_cxl_io_rx_pld = ul_rx_pld[255:0];
			end
			3'b011: begin
				ul_rx_done = i_cxl_mem_rx_done;
				i_cxl_mem_rx_valid = ul_rx_valid;
				i_cxl_mem_rx_header[97-:3] = 3'b011;
				i_cxl_mem_rx_pld = ul_rx_pld[511:0];
			end
			3'b010: begin
				ul_rx_done = i_cxl_cache_rx_done;
				i_cxl_cache_rx_valid = ul_rx_valid;
				i_cxl_cache_rx_header[112-:3] = 3'b010;
				i_cxl_cache_rx_pld = ul_rx_pld[511:0];
			end
			default: ul_rx_done = 1'b1;
		endcase
	end
	always @(posedge clk)
		if (!rst_n) begin
			current_to_ul_state <= 3'd4;
			to_ul_rr_cnt <= 0;
		end
		else begin
			current_to_ul_state <= next_to_ul_state;
			to_ul_rr_cnt <= to_ul_rr_cnt + 1;
		end
	always @(*) begin
		if (_sv2v_0)
			;
		next_to_ul_state = current_to_ul_state;
		case (current_to_ul_state)
			3'd4:
				case (to_ul_rr_cnt[1:0])
					2'b00:
						if (i_pcie_tx_done)
							next_to_ul_state = 3'd0;
						else if (i_cxl_io_tx_done)
							next_to_ul_state = 3'd1;
						else if (i_cxl_mem_tx_done)
							next_to_ul_state = 3'd2;
						else if (i_cxl_cache_tx_done)
							next_to_ul_state = 3'd3;
					2'b01:
						if (i_cxl_cache_tx_done)
							next_to_ul_state = 3'd3;
						else if (i_pcie_tx_done)
							next_to_ul_state = 3'd0;
						else if (i_cxl_io_tx_done)
							next_to_ul_state = 3'd1;
						else if (i_cxl_mem_tx_done)
							next_to_ul_state = 3'd2;
					2'b10:
						if (i_cxl_mem_tx_done)
							next_to_ul_state = 3'd2;
						else if (i_cxl_cache_tx_done)
							next_to_ul_state = 3'd3;
						else if (i_pcie_tx_done)
							next_to_ul_state = 3'd0;
						else if (i_cxl_io_tx_done)
							next_to_ul_state = 3'd1;
					2'b11:
						if (i_cxl_io_tx_done)
							next_to_ul_state = 3'd1;
						else if (i_cxl_mem_tx_done)
							next_to_ul_state = 3'd2;
						else if (i_cxl_cache_tx_done)
							next_to_ul_state = 3'd3;
						else if (i_pcie_tx_done)
							next_to_ul_state = 3'd0;
				endcase
			3'd0:
				if ((i_pcie_tx_done && i_pcie_tx_eop) && ul_tx_valid)
					next_to_ul_state = 3'd4;
			3'd1:
				if (i_cxl_io_tx_done && ul_tx_valid)
					next_to_ul_state = 3'd4;
			3'd2:
				if (i_cxl_mem_tx_done && ul_tx_valid)
					next_to_ul_state = 3'd4;
			3'd3:
				if (i_cxl_cache_tx_done && ul_tx_valid)
					next_to_ul_state = 3'd4;
		endcase
	end
	always @(*) begin
		if (_sv2v_0)
			;
		ul_tx_pld = 1'sb0;
		ul_tx_header = 1'sb0;
		ul_tx_done = 1'b0;
		i_pcie_tx_valid = 1'b0;
		i_cxl_io_tx_valid = 1'b0;
		i_cxl_mem_tx_valid = 1'b0;
		i_cxl_cache_tx_valid = 1'b0;
		case (current_to_ul_state)
			3'd0: begin
				ul_tx_pld[255:0] = i_pcie_tx_pld;
				ul_tx_header[1026-:3] = 3'b001;
				ul_tx_header[1023-:ucie_pkg_MAX_UL_HEADER_WIDTH] = i_pcie_tx_header;
				ul_tx_done = i_pcie_tx_done;
				i_pcie_tx_valid = ul_tx_valid;
			end
			3'd1: begin
				ul_tx_pld = i_cxl_io_tx_pld;
				ul_tx_header[1026-:3] = 3'b100;
				ul_tx_header[1023-:ucie_pkg_MAX_UL_HEADER_WIDTH] = i_cxl_io_tx_header;
				ul_tx_done = i_cxl_io_tx_done;
				i_cxl_io_tx_valid = ul_tx_valid;
			end
			3'd2: begin
				ul_tx_pld = i_cxl_mem_tx_pld;
				ul_tx_header[1026-:3] = 3'b011;
				ul_tx_header[1023-:ucie_pkg_MAX_UL_HEADER_WIDTH] = i_cxl_mem_tx_header;
				ul_tx_done = i_cxl_mem_tx_done;
				i_cxl_mem_tx_valid = ul_tx_valid;
			end
			3'd3: begin
				ul_tx_pld = i_cxl_cache_tx_pld;
				ul_tx_header[1026-:3] = 3'b010;
				ul_tx_header[1023-:ucie_pkg_MAX_UL_HEADER_WIDTH] = i_cxl_cache_tx_header;
				ul_tx_done = i_cxl_cache_tx_done;
				i_cxl_cache_tx_valid = ul_tx_valid;
			end
		endcase
	end
	initial _sv2v_0 = 0;
endmodule

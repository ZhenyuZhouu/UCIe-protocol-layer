module tb_ucie_protocol_wrapper;
	reg clk;
	reg rst_n;
	reg engine_enable;
	localparam signed [31:0] ucie_pkg_MAX_UL_HEADER_WIDTH = 1024;
	reg [1026:0] ul_rx_header;
	reg [1023:0] ul_rx_pld;
	reg ul_rx_valid;
	wire ul_rx_done;
	wire [1026:0] ul_tx_header;
	wire [1023:0] ul_tx_pld;
	wire ul_tx_done;
	reg ul_tx_valid;
	reg [18:0] fdi_rx_header;
	reg [1023:0] fdi_rx_pld;
	reg fdi_rx_valid;
	wire fdi_rx_done;
	wire [18:0] fdi_tx_header;
	wire [1023:0] fdi_tx_pld;
	wire fdi_tx_done;
	reg fdi_tx_valid;
	ucie_protocol_wrapper #(
		.NUM_PROTOCOLS(4),
		.FLIT_WIDTH(256),
		.MAX_OUTSTANDING_TLPs(6)
	) dut(
		.clk(clk),
		.rst_n(rst_n),
		.engine_enable(engine_enable),
		.ul_rx_header(ul_rx_header),
		.ul_rx_pld(ul_rx_pld),
		.ul_rx_valid(ul_rx_valid),
		.ul_rx_done(ul_rx_done),
		.ul_tx_header(ul_tx_header),
		.ul_tx_pld(ul_tx_pld),
		.ul_tx_done(ul_tx_done),
		.ul_tx_valid(ul_tx_valid),
		.fdi_rx_header(fdi_rx_header),
		.fdi_rx_pld(fdi_rx_pld),
		.fdi_rx_valid(fdi_rx_valid),
		.fdi_rx_done(fdi_rx_done),
		.fdi_tx_header(fdi_tx_header),
		.fdi_tx_pld(fdi_tx_pld),
		.fdi_tx_done(fdi_tx_done),
		.fdi_tx_valid(fdi_tx_valid)
	);
	initial begin
		clk = 0;
		forever #(5) clk = ~clk;
	end
	initial begin
		rst_n = 0;
		#(20) rst_n = 1;
	end
	initial begin
		engine_enable = 1'b1;
		ul_rx_valid = 0;
		ul_rx_pld = 1'sb0;
		ul_rx_header = 1'sb0;
		ul_tx_valid = 1;
		fdi_rx_valid = 0;
		fdi_rx_pld = 1'sb0;
		fdi_rx_header = 1'sb0;
		fdi_tx_valid = 1;
		@(posedge rst_n)
			;
		@(posedge clk)
			;
		$display("--- Reset Released ---");
		$display("--- Test 1: Sending PCIe TLP from User Logic ---");
		ul_rx_header[1026-:3] = 3'b001;
		ul_rx_header[87:83] = 5'b00001;
		ul_rx_header[97:88] = 10'd1;
		ul_rx_pld = 1024'hdeadbeef12345678;
		ul_rx_valid = 1;
		wait (ul_rx_done == 1'b1)
			;
		repeat (100) @(posedge clk)
			;
		ul_rx_valid = 0;
		$display("User Logic TX: PCIe Packet Accpeted by Wrapper.");
		$display("--- Test 2: Receiving CXL.mem Flit from FDI ---");
		fdi_rx_header[18-:3] = 3'b001;
		fdi_rx_header[12-:3] = 3'b011;
		fdi_rx_pld = 1024'hcafebabe87654321;
		fdi_rx_valid = 1;
		wait (fdi_rx_done == 1'b1)
			;
		$display("FDI RX: CXL.mem Flit Accepted by Wrapper.");
		#(100)
			;
		repeat (100) @(posedge clk)
			;
		fdi_rx_valid = 0;
		$display("--- Simulation Finished ---");
	end
endmodule

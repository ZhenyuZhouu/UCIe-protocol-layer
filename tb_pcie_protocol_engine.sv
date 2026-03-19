module tb_pcie_protocol_engine
	import ucie_pkg::*;
();
parameter int			FLIT_WIDTH = 256;
parameter int			MAX_OUTSTANDING_TLPs = 6;
parameter int			clk_period = 10;

logic 					iclk, irst_n;
logic [255:0]			itlp_rx_pld;
pcie_tlp_header_pack	itlp_rx_header;
logic					itlp_rx_valid;
logic					itlp_rx_done;
logic [255:0]			itlp_tx_pld;
pcie_tlp_header_pack	itlp_tx_header;
logic					itlp_tx_valid;
logic					itlp_tx_done;
ucie_flit_header_pack	ifdi_tx_header;
logic [FLIT_WIDTH-1:0]	ifdi_tx_data;
logic					ifdi_tx_valid;
logic					ifdi_tx_done;
ucie_flit_header_pack	ifdi_rx_header;
logic [FLIT_WIDTH-1:0]	ifdi_rx_data;
logic					ifdi_rx_done;
logic					ifdi_rx_valid;


logic [255:0]			itest_pattern_tlp_pld;

pcie_protocol_engine #(
	.FLIT_WIDTH(FLIT_WIDTH),
	.MAX_OUTSTANDING_TLPs(MAX_OUTSTANDING_TLPs)
) DUT (
	.engine_enable(1'b1),
	.clk(iclk),
	.rst_n(irst_n),
	
	.tlp_rx_pld(itlp_rx_pld),
	.tlp_rx_header(itlp_rx_header),
	.tlp_rx_valid(itlp_rx_valid),
	.tlp_rx_done(itlp_rx_done),
	
	.tlp_tx_pld(itlp_tx_pld),
	.tlp_tx_header(itlp_tx_header),
	.tlp_tx_valid(itlp_tx_valid),
	.tlp_tx_done(itlp_tx_done),
	
	.fdi_tx_header(ifdi_tx_header),
	.fdi_tx_data(ifdi_tx_data),
	.fdi_tx_valid(ifdi_tx_valid),
	.fdi_tx_done(ifdi_tx_done),
	
	.fdi_rx_header(ifdi_rx_header),
	.fdi_rx_data(ifdi_rx_data),
	.fdi_rx_done(ifdi_rx_done),
	.fdi_rx_valid(ifdi_rx_valid)
);
//clock generation
initial begin
	iclk = 0;
	forever #(clk_period/2) iclk = ~iclk;
end
//reset generation
initial begin
	irst_n = 0;
	#(clk_period * 5);
	irst_n = 1;
end
//test pattern generator
initial begin
	for (int i=0; i<256; i++) begin
		itest_pattern_tlp_pld[i] = i[0];
	end
end

    // drive a TLP after reset
    initial begin
        // default drive values
        itlp_rx_valid = 1'b0;
        itlp_rx_pld   = '0;
        itlp_rx_header = '0;

        // wait for reset release
        @(posedge irst_n);
        repeat (2) @(posedge iclk);

        // set header fields properly
        itlp_rx_header.length = 10'd256; // example: 4 DW (adjust as needed)
        itlp_rx_header.typ    = TLP_MEM_READ_32;
        itlp_rx_header.tag    = 6'd3;
        itlp_rx_header.fmt    = DATA_3DW;

        // apply payload and pulse valid for one clock
        itlp_rx_pld = itest_pattern_tlp_pld;
        itlp_rx_valid = 1'b1;


        // wait and observe
        repeat (200) @(posedge iclk);
        $display("TB finished");
    end

endmodule

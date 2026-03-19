import ucie_pkg::*; 
module ucie_protocol_wrapper #(
	parameter NUM_PROTOCOLS = 4, //PCIe, CXL.io, CXL.mem, CXL.cache
	) 

	(
	input clk,    
	input rst_n,  
	
	//pre protocol interface(upper layer)
	input ucie_flit_header_pack			ul_rx_header,
	input [FLIT_WIDTH-1:0]				ul_rx_pld,
	input logic							ul_rx_valid,
	output logic						ul_rx_daone,

	output ucie_flit_header_pack		ul_tx_header,
	output [FLIT_WIDTH-1:0]				ul_tx_pld,
	output logic						ul_tx_done,
	input logic							ul_tx_valid,

	//FDI Rx
	input ucie_flit_header_pack			fdi_rx_header,
	input logic [1023:0]				fdi_rx_pld,
	input logic							fdi_rx_valid,
	output logic						fdi_rx_done,

	//FDI Tx
	output ucie_flit_header_pack		fdi_tx_header,
	output logic [1023:0]				fdi_tx_pld,
	output logic						fdi_tx_done,
	input logic							fdi_tx_valid
);

logic cxl_fdi_rx_valid, pcie_fdi_rx_valid;
logic [FLIT_WIDTH-1:0]					fdi_to_pcie_pld, fdi_to_io_pld, fdi_to_mem_pld, fdi_to_cache_pld;
logic []								fdi_to_pcie_header, fdi_to_io_header, fdi_to_mem_header, fdi_to_cache_header;
logic pcie_instan_tx_done, io_to_fdi_done, mem_to_fdi_done, cache_to_fdi_done;
logic []								pcie_to_fdi_header, io_to_fdi_header, mem_to_fdi_header, cache_to_fdi_header;
state_fdi_tx							current_fdi_tx_state, next_fdi_tx_state;
logic									pcie_to_fdi_valid, io_to_fdi_valid, mem_to_fdi_valid, cache_to_fdi_valid;
logic [15:0]							fdi_tx_rr_cnt;

typedef enum logic [2:0] {
	FDI_TX_IDLE,
	FDI_TX_PCIE,
	FDI_TX_IO,
	FDI_TX_MEM,
	FDI_TX_CACHE
} state_fdi_tx;


pcie_protocol_engine  #(
		.FLIT_WIDTH (256),
		.MAX_OUTSTANDING (6)
	) pcie_instan(
		.engine_enable	(engine_enable),	
		.clk          	(clk),
		.rst_n      	(rst_n),

		.tlp_rx_pld		(),
		.tlp_rx_header	(),
		.tlp_rx_valid	(),
		.tlp_rx_done	(),

		.tlp_tx_pld		(),
		.tlp_tx_header	(),
		.tlp_tx_valid	(),
		.tlp_tx_done	(),

		.fdi_tx_header	(),
		.fdi_tx_pld   	(),
		.fdi_tx_done  	(),
		.fdi_tx_valid 	(),

		.fdi_rx_haeder	(),
		.fdi_rx_pld   	(),
		.fdi_rx_done  	(),
		.fdi_rx_valid 	()
	);

cxl_protocol_engine	#(
		.FLIT_WIDTH        	(256),
	) cxl_instan(
		.engine_enable      (engine_enable),
		.clk                (clk),
		.rst_n              (rst_n),

		.fdi_rx_pld			(),
		.fdi_rx_valid       (),
		.fdi_rx_header      (),
		.fdi_rx_done        (),

		.fdi_tx_pld         (),
		.fdi_tx_done        (),
		.fdi_tx_valid       (),
		.fdi_tx_header      (),

		.cxl_io_rx_pld      (),
		.cxl_io_rx_header   (),
		.cxl_io_rx_valid    (),
		.cxl_io_rx_done     (),

		.cxl_io_tx_pld      (),
		.cxl_io_tx_header   (),
		.cxl_io_tx_valid    (),
		.cxl_io_tx_done     (),

		.cxl_mem_rx_pld      (),
		.cxl_mem_rx_header   (),
		.cxl_mem_rx_valid    (),
		.cxl_mem_rx_done     (),

		.cxl_mem_tx_pld      (),
		.cxl_mem_tx_header   (),
		.cxl_mem_tx_valid    (),
		.cxl_mem_tx_done     (),

		.cxl_cache_rx_pld    (),
		.cxl_cache_rx_header (),
		.cxl_cache_rx_valid  (),
		.cxl_cache_rx_done   (),

		.cxl_cache_tx_pld    (),
		.cxl_cache_tx_header (),
		.cxl_cache_tx_valid  (),
		.cxl_cache_tx_done   (),
	);

//===================================
//fdi Rx assignments
//===================================

//valid signal assignment
assign cxl_fdi_rx_valid = (!fdi_rx_valid || fdi_rx_header.protocol_id==PROTOCOL_PCIE) ? 0 : 1;
assign pcie_fdi_rx_valid = (fdi_rx_valid && fdi_rx_header.protocol_id==PROTOCOL_PCIE) ? 1 : 0;

//fdi data assignment
assign fdi_to_pcie_pld  = fdi_rx_pld[FLIT_WIDTH-1:0]; 
assign fdi_to_io_pld    = fdi_rx_pld[FLIT_WIDTH-1:0];
assign fdi_to_cache_pld = fdi_rx_pld[511:0];
assign fdi_to_mem_pld   = fdi_rx_pld[511:0];

//header assign
assign fdi_to_pcie_header	= fdi_rx_header;
assign fdi_to_io_header		= fdi_rx_header;
assign fdi_to_mem_header	= fdi_rx_header;
assign fdi_to_cache_header  = fdi_rx_header;

//Rx done
always_comb begin
    fdi_rx_done = 1'b0;
    
    if (fdi_rx_valid) begin
        case (fdi_rx_header.protocol_id)
            PROTOCOL_PCIE:       fdi_rx_done = pcie_instan_rx_done; //name need to be change
            PROTOCOL_CXL_IO:     fdi_rx_done = cxl_io_rx_done; 
            PROTOCOL_CXL_CACHE:  fdi_rx_done = cxl_cache_rx_done;   
            PROTOCOL_CXL_MEM:    fdi_rx_done = cxl_mem_rx_done;
            default:             fdi_rx_done = 1'b1; 
        endcase
    end
end

//=======================================
//fdi Tx FSM
//=======================================
always_ff @(posedge clk or negedge rst_n) begin
	if (!rst_n) begin
		current_fdi_tx_state <= FDI_TX_IDLE;
	end else begin
		current_fdi_tx_state <= next_fdi_tx_state;
	end
end

always_comb begin
	next_fdi_tx_state = current_fdi_tx_state;
	case (current_fdi_tx_state)
		FDI_TX_IDLE: begin
			fdi_tx_rr_cnt = fdi_tx_rr_cnt + 1;
			case (fdi_tx_rr_cnt[1:0])
				2'b00: begin
					if (pcie_to_fdi_valid) begin
						next_fdi_tx_state = FDI_TX_PCIE;
					end else if (io_to_fdi_valid) begin
						next_fdi_tx_state = FDI_TX_IO;
					end else if (mem_to_fdi_valid) begin
						next_fdi_tx_state = FDI_TX_MEM;
					end else if (cache_to_fdi_valid) begin
						next_fdi_tx_state = FDI_TX_CACHE;
					end
				end
				2'b01: begin
					if (io_to_fdi_valid) begin
						next_fdi_tx_state = FDI_TX_IO;
					end else if (mem_to_fdi_valid) begin
						next_fdi_tx_state = FDI_TX_MEM;
					end else if (cache_to_fdi_valid) begin
						next_fdi_tx_state = FDI_TX_CACHE;
					end else if (pcie_to_fdi_valid) begin
						next_fdi_tx_state = FDI_TX_PCIE;
					end
				end
				2'b10: begin
					if (mem_to_fdi_valid) begin
						next_fdi_tx_state = FDI_TX_MEM;
					end else if (cache_to_fdi_valid) begin
						next_fdi_tx_state = FDI_TX_CACHE;
					end else if (pcie_to_fdi_valid) begin
						next_fdi_tx_state = FDI_TX_PCIE;
					end else if (io_to_fdi_valid) begin
						next_fdi_tx_state = FDI_TX_IO;
					end
				end
				2'b11: begin
					if (cache_to_fdi_valid) begin
						next_fdi_tx_state = FDI_TX_CACHE;
					end else if (pcie_to_fdi_valid) begin
						next_fdi_tx_state = FDI_TX_PCIE;
					end else if (io_to_fdi_valid) begin
						next_fdi_tx_state = FDI_TX_IO;
					end else if (mem_to_fdi_valid) begin
						next_fdi_tx_state = FDI_TX_MEM;
					end
				end
			endcase
		end
		FDI_TX_PCIE: begin
			if ((pcie_to_fdi_header.typ == TLP_START_ONLY || pcie_to_fdi_header.typ == TLP_END) && pcie_to_fdi_valid) begin
				next_fdi_tx_state = FDI_TX_IDLE;
			end
		end

		FDI_TX_IO: begin
			if (io_to_fdi_valid && (io_to_fdi_header.typ == TLP_START_ONLY || io_to_fdi_header.typ == TLP_END)) begin
				next_fdi_tx_state = FDI_TX_IO;
			end
		end

		FDI_TX_MEM: begin
			if (mem_to_fdi_valid && (mem_to_fdi_header.typ == TLP_END)) begin
				next_fdi_tx_state = FDI_TX_IDLE;
			end
		end

		FDI_TX_CACHE: begin
			if (cache_to_fdi_valid && (cache_to_fdi_header.typ == TLP_END)) begin
				next_fdi_tx_state = FDI_TX_IDLE
			end
		end
		default : /* default */;
	endcase
end

always_comb begin
	fdi_tx_done = 0;
	fdi_tx_pld = 0;
	fdi_tx_header = 0;

	case (current_fdi_tx_state)
		FDI_TX_PCIE: begin
			fdi_tx_done = pcie_to_fdi_valid;
			fdi_tx_pld = pcie_to_fdi_pld;
			fdi_tx_header = pcie_to_fdi_header;
			pcie_to_fdi_done = 1'b1;
		end

		FDI_TX_IO: begin
			fdi_tx_done = io_to_fdi_valid;
			fdi_tx_pld = io_to_fdi_pld;
			fdi_tx_header = io_to_fdi_header;
			io_to_fdi_done = 1'b1;
		end

		FDI_TX_MEM: begin
			fdi_tx_done = mem_to_fdi_valid;
			fdi_tx_pld = mem_to_fdi_pld;
			fdi_tx_header = mem_to_fdi_header;
			mem_to_fdi_done = 1'b1;
		end

		FDI_TX_CACHE: begin
			fdi_tx_done = cache_to_fdi_valid;
			fdi_tx_pld = cache_to_fdi_pld;
			fdi_tx_header = cache_to_fdi_header;
			cache_to_fdi_done = 1'b1;
		end
	
		default : begin
			fdi_tx_done = 0;
			fdi_tx_pld = 0;
			fdi_tx_header = 0;

		end
	endcase
end


assign fdi_tx_valid = (pcie_instan_tx_done || cxl_io_tx_done || cxl_mem_tx_done || cxl_cache_tx_done) ? 1 : 0;

assign fdi_tx_header = (pcie_instan_tx_done) ? pcie_to_fdi_header :
						(io_to_fdi_done) ? io_to_fdi_header :
						(mem_to_fdi_done) ? mem_to_fdi_header :
						(cache_to_fdi_done) ? cache_to_fdi_header : 0;

assign fdi_tx_pld = (pcie_instan_tx_done) ? pcie_to_fdi_pld :
						(io_to_fdi_done) ? io_to_fdi_pld :
						(mem_to_fdi_done) ? mem_to_fdi_pld :
						(cache_to_fdi_done) ? cache_to_fdi_pld : 0;
		

//=======================================
//user logic Rx assignments
//=======================================


//=======================================
//user logic Tx assignments
//=======================================


endmodule : ucie_protocol_wrapper
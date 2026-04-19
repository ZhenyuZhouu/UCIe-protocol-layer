import ucie_pkg::*; 
module ucie_protocol_wrapper #(
	parameter NUM_PROTOCOLS = 4, //PCIe, CXL.io, CXL.mem, CXL.cache
	parameter FLIT_WIDTH = 256,
    parameter MAX_OUTSTANDING_TLPs = 6
	) 
	(
	input clk,    
	input rst_n,  
	input engine_enable,
	
	//pre protocol interface(upper layer)
	input ul_generic_header_pack		ul_rx_header,
	input logic [1023:0]				ul_rx_pld,
	input logic							ul_rx_valid,
	output logic						ul_rx_done,

	output ul_generic_header_pack		ul_tx_header,
	output logic [1023:0]				ul_tx_pld,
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

typedef enum logic [2:0] {
	FDI_TX_IDLE,
	FDI_TX_CXL,
	FDI_TX_PCIE
} state_fdi_tx;

typedef enum logic [2:0] {
	TO_UL_PCIE,
	TO_UL_CXL_IO,
	TO_UL_CXL_MEM,
	TO_UL_CXL_CACHE,
	TO_UL_IDLE
} state_ul_tx;

logic 									fdi_to_pcie_valid, fdi_to_cxl_valid;
logic [FLIT_WIDTH-1:0]					fdi_to_pcie_pld, fdi_to_cxl_pld;
ucie_flit_header_pack					fdi_to_pcie_header, fdi_to_cxl_header;
logic									fdi_to_pcie_done, fdi_to_cxl_done;
wire ucie_flit_header_pack				pcie_to_fdi_header;
wire ucie_flit_header_pack				cxl_to_fdi_header;
logic [FLIT_WIDTH-1:0]					pcie_to_fdi_pld, cxl_to_fdi_pld;
logic 									pcie_to_fdi_done, cxl_to_fdi_done;
logic									pcie_to_fdi_valid, cxl_to_fdi_valid;
logic									fdi_tx_rr_cnt;
logic                                   cxl_fdi_tx_half_sent;
state_fdi_tx							current_fdi_tx_state, next_fdi_tx_state;

logic									i_pcie_rx_valid, i_cxl_io_rx_valid, i_cxl_mem_rx_valid, i_cxl_cache_rx_valid;
pcie_tlp_header_pack					i_pcie_rx_header, i_cxl_io_rx_header;
cxl_cache_header_pack					i_cxl_cache_rx_header;
cxl_mem_header_pack						i_cxl_mem_rx_header;
logic [255:0]							i_pcie_rx_pld, i_cxl_io_rx_pld; 
logic [511:0]							i_cxl_mem_rx_pld, i_cxl_cache_rx_pld;
logic									i_pcie_rx_done, i_cxl_io_rx_done, i_cxl_cache_rx_done, i_cxl_mem_rx_done;

state_ul_tx								current_to_ul_state, next_to_ul_state;
logic [15:0]								to_ul_rr_cnt;

logic									i_pcie_tx_valid, i_cxl_io_tx_valid, i_cxl_mem_tx_valid, i_cxl_cache_tx_valid;
pcie_tlp_header_pack					i_pcie_tx_header, i_cxl_io_tx_header;
cxl_cache_header_pack					i_cxl_cache_tx_header;
cxl_mem_header_pack						i_cxl_mem_tx_header;
logic [255:0]							i_pcie_tx_pld, i_cxl_io_tx_pld;
logic [511:0]							 i_cxl_mem_tx_pld, i_cxl_cache_tx_pld;
logic									i_pcie_tx_done, i_cxl_io_tx_done, i_cxl_cache_tx_done, i_cxl_mem_tx_done;
logic									i_pcie_tx_eop;



pcie_protocol_engine  #(
		.FLIT_WIDTH (FLIT_WIDTH),
		.MAX_OUTSTANDING_TLPs (MAX_OUTSTANDING_TLPs)
	) pcie_instan(
		.engine_enable	(engine_enable),	
		.clk          	(clk),
		.rst_n      	(rst_n),

		.tlp_rx_pld		(i_pcie_rx_pld),
		.tlp_rx_header	(i_pcie_rx_header),
		.tlp_rx_valid	(i_pcie_rx_valid),
		.tlp_rx_done	(i_pcie_rx_done),

		.tlp_tx_pld		(i_pcie_tx_pld),
		.tlp_tx_header	(i_pcie_tx_header),
		.tlp_tx_valid	(i_pcie_tx_valid),
		.tlp_tx_done	(i_pcie_tx_done),
		.tlp_tx_eop		(i_pcie_tx_eop),

		.fdi_tx_header	(pcie_to_fdi_header),
		.fdi_tx_pld   	(pcie_to_fdi_pld),
		.fdi_tx_done  	(pcie_to_fdi_done),
		.fdi_tx_valid 	(pcie_to_fdi_valid),

		.fdi_rx_header	(fdi_to_pcie_header),
		.fdi_rx_pld   	(fdi_to_pcie_pld),
		.fdi_rx_done  	(fdi_to_pcie_done),
		.fdi_rx_valid 	(fdi_to_pcie_valid)
	);

cxl_protocol_engine	#(
		.FLIT_WIDTH        	(256)
	) cxl_instan(
		.engine_enable      (engine_enable),
		.clk                (clk),
		.rst_n              (rst_n),

		.fdi_rx_pld			(fdi_to_cxl_pld),
		.fdi_rx_valid       (fdi_to_cxl_valid),
		.fdi_rx_header      (fdi_to_cxl_header),
		.fdi_rx_done        (fdi_to_cxl_done),

		.fdi_tx_pld         (cxl_to_fdi_pld),
		.fdi_tx_done        (cxl_to_fdi_done),
		.fdi_tx_valid       (cxl_to_fdi_valid),
		.fdi_tx_header      (cxl_to_fdi_header),

		.cxl_io_rx_pld      (i_cxl_io_rx_pld),
		.cxl_io_rx_header   (i_cxl_io_rx_header),
		.cxl_io_rx_valid    (i_cxl_io_rx_valid),
		.cxl_io_rx_done     (i_cxl_io_rx_done),

		.cxl_io_tx_pld      (i_cxl_io_tx_pld),
		.cxl_io_tx_header   (i_cxl_io_tx_header),
		.cxl_io_tx_valid    (i_cxl_io_tx_valid),
		.cxl_io_tx_done     (i_cxl_io_tx_done),

		.cxl_mem_rx_pld      (i_cxl_mem_rx_pld),
		.cxl_mem_rx_header   (i_cxl_mem_rx_header),
		.cxl_mem_rx_valid    (i_cxl_mem_rx_valid),
		.cxl_mem_rx_done     (i_cxl_mem_rx_done),

		.cxl_mem_tx_pld      (i_cxl_mem_tx_pld),
		.cxl_mem_tx_header   (i_cxl_mem_tx_header),
		.cxl_mem_tx_valid    (i_cxl_mem_tx_valid),
		.cxl_mem_tx_done     (i_cxl_mem_tx_done),

		.cxl_cache_rx_pld    (i_cxl_cache_rx_pld),
		.cxl_cache_rx_header (i_cxl_cache_rx_header),
		.cxl_cache_rx_valid  (i_cxl_cache_rx_valid),
		.cxl_cache_rx_done   (i_cxl_cache_rx_done),

		.cxl_cache_tx_pld    (i_cxl_cache_tx_pld),
		.cxl_cache_tx_header (i_cxl_cache_tx_header),
		.cxl_cache_tx_valid  (i_cxl_cache_tx_valid),
		.cxl_cache_tx_done   (i_cxl_cache_tx_done)
	);

//===================================
//fdi Rx assignments
//===================================
assign fdi_to_pcie_valid = (fdi_rx_valid && fdi_rx_header.protocol_id == PROTOCOL_PCIE) ? 1'b1 : 1'b0;
assign fdi_to_cxl_valid  = (fdi_rx_valid && fdi_rx_header.protocol_id != PROTOCOL_PCIE) ? 1'b1 : 1'b0;

assign fdi_to_pcie_pld    = fdi_rx_pld[FLIT_WIDTH-1:0];
assign fdi_to_pcie_header = fdi_rx_header;

assign fdi_to_cxl_pld     = fdi_rx_pld[FLIT_WIDTH-1:0];
assign fdi_to_cxl_header  = fdi_rx_header;

always_comb begin
    fdi_rx_done = 1'b0;
    if (fdi_rx_valid) begin
        if (fdi_rx_header.protocol_id == PROTOCOL_PCIE)
            fdi_rx_done = fdi_to_pcie_done;
        else
            fdi_rx_done = fdi_to_cxl_done;
    end
end



//=======================================
//fdi Tx FSM
//=======================================

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        current_fdi_tx_state <= FDI_TX_IDLE;
        fdi_tx_rr_cnt        <= 1'b0;
        cxl_fdi_tx_half_sent <= 1'b0;
    end else begin
        current_fdi_tx_state <= next_fdi_tx_state;
        if (current_fdi_tx_state == FDI_TX_IDLE) begin
            fdi_tx_rr_cnt <= ~fdi_tx_rr_cnt; 
            cxl_fdi_tx_half_sent <= 1'b0;
        end else if (current_fdi_tx_state == FDI_TX_CXL && cxl_to_fdi_done && fdi_tx_valid) begin
            if (cxl_to_fdi_header.protocol_id == PROTOCOL_CXL_MEM ||
                cxl_to_fdi_header.protocol_id == PROTOCOL_CXL_CACHE) begin
                cxl_fdi_tx_half_sent <= ~cxl_fdi_tx_half_sent;
            end else begin
                cxl_fdi_tx_half_sent <= 1'b0;
            end
        end else if (current_fdi_tx_state != FDI_TX_CXL) begin
            cxl_fdi_tx_half_sent <= 1'b0;
        end
    end
end

always_comb begin
    next_fdi_tx_state = current_fdi_tx_state;

    case (current_fdi_tx_state)
        FDI_TX_IDLE: begin
            if (fdi_tx_rr_cnt == 1'b0) begin
                if (pcie_to_fdi_done) begin
                	next_fdi_tx_state = FDI_TX_PCIE;
                end else if (cxl_to_fdi_done) begin  
                	next_fdi_tx_state = FDI_TX_CXL;
               	end
            end else begin
                if (cxl_to_fdi_done) begin       
                	next_fdi_tx_state = FDI_TX_CXL;
                end else if (pcie_to_fdi_done) begin 
                	next_fdi_tx_state = FDI_TX_PCIE;
                end
            end
        end

        FDI_TX_PCIE: begin
            if (pcie_to_fdi_done && fdi_tx_valid) begin
                next_fdi_tx_state = FDI_TX_IDLE;
            end
        end

        FDI_TX_CXL: begin
            if (cxl_to_fdi_done && fdi_tx_valid) begin
                if (cxl_to_fdi_header.protocol_id == PROTOCOL_CXL_IO) begin
                    next_fdi_tx_state = FDI_TX_IDLE;
                end else if ((cxl_to_fdi_header.protocol_id == PROTOCOL_CXL_MEM ||
                                cxl_to_fdi_header.protocol_id == PROTOCOL_CXL_CACHE) &&
                               cxl_fdi_tx_half_sent) begin
                    next_fdi_tx_state = FDI_TX_IDLE;
                end
            end
        end
        default: next_fdi_tx_state = FDI_TX_IDLE;
    endcase
end

always_comb begin
    fdi_tx_done   = 1'b0; 
    fdi_tx_pld    = '0;
    fdi_tx_header = '0;
    
    pcie_to_fdi_valid = 1'b0; 
    cxl_to_fdi_valid  = 1'b0; 

    case (current_fdi_tx_state)
        FDI_TX_PCIE: begin
            fdi_tx_done      = pcie_to_fdi_done;
            fdi_tx_pld       = pcie_to_fdi_pld;
            fdi_tx_header    = pcie_to_fdi_header;
            pcie_to_fdi_valid= fdi_tx_valid;
        end

        FDI_TX_CXL: begin
            fdi_tx_done      = cxl_to_fdi_done;
            fdi_tx_pld       = cxl_to_fdi_pld;
            fdi_tx_header    = cxl_to_fdi_header;
            cxl_to_fdi_valid = fdi_tx_valid;
        end
    endcase
end


//=======================================
//Rx from user logic
//=======================================
always_comb begin
	i_pcie_rx_valid = 1'b0;
	i_cxl_io_rx_valid = 1'b0;
	i_cxl_mem_rx_valid = 1'b0;
	i_cxl_cache_rx_valid = 1'b0;
	ul_rx_done = 1'b0;

	i_pcie_rx_pld = ul_rx_pld[255:0];
	i_cxl_io_rx_pld = ul_rx_pld[255:0];
	i_cxl_mem_rx_pld = ul_rx_pld[511:0];
	i_cxl_cache_rx_pld = ul_rx_pld[511:0];

	i_pcie_rx_header = ul_rx_header.raw_header;
	i_cxl_io_rx_header = ul_rx_header.raw_header;
	i_cxl_mem_rx_header = ul_rx_header.raw_header;
	i_cxl_cache_rx_header = ul_rx_header.raw_header;

	case(ul_rx_header.protocol_id)
		PROTOCOL_PCIE: begin
			ul_rx_done = i_pcie_rx_done;
			i_pcie_rx_valid = ul_rx_valid;
			i_pcie_rx_header.protocol_id = PROTOCOL_PCIE;
			i_pcie_rx_pld = ul_rx_pld[255:0];

		end
		PROTOCOL_CXL_IO: begin
			ul_rx_done = i_cxl_io_rx_done;
			i_cxl_io_rx_valid = ul_rx_valid;
			i_cxl_io_rx_header.protocol_id = PROTOCOL_CXL_IO;
			i_cxl_io_rx_pld = ul_rx_pld[255:0];

		end
		PROTOCOL_CXL_MEM: begin
			ul_rx_done = i_cxl_mem_rx_done;
			i_cxl_mem_rx_valid = ul_rx_valid;
			i_cxl_mem_rx_header.protocol_id = PROTOCOL_CXL_MEM;
			i_cxl_mem_rx_pld = ul_rx_pld[511:0];

		end
		PROTOCOL_CXL_CACHE: begin
			ul_rx_done = i_cxl_cache_rx_done;
			i_cxl_cache_rx_valid = ul_rx_valid;
			i_cxl_cache_rx_header.protocol_id = PROTOCOL_CXL_CACHE;
			i_cxl_cache_rx_pld = ul_rx_pld[511:0];

		end
		default: ul_rx_done = 1'b1;
	endcase
end


//=======================================
//Tx to user logic
//=======================================
always_ff @(posedge clk or negedge rst_n) begin
	if (!rst_n) begin
		current_to_ul_state <= TO_UL_IDLE;
		to_ul_rr_cnt <= 0;
	end else begin
		current_to_ul_state <= next_to_ul_state;
		to_ul_rr_cnt <= to_ul_rr_cnt + 1;
	end
end

always_comb begin
	next_to_ul_state 	= current_to_ul_state;
	case (current_to_ul_state)
		
		TO_UL_IDLE: begin
			case (to_ul_rr_cnt[1:0])
				2'b00: begin
					if (i_pcie_tx_done) begin
						next_to_ul_state = TO_UL_PCIE;
					end else if (i_cxl_io_tx_done) begin
						next_to_ul_state = TO_UL_CXL_IO;
					end else if (i_cxl_mem_tx_done) begin
						next_to_ul_state = TO_UL_CXL_MEM;
					end else if (i_cxl_cache_tx_done) begin
						next_to_ul_state = TO_UL_CXL_CACHE;
					end
					
				end
				2'b01: begin
					if (i_cxl_cache_tx_done) begin
						next_to_ul_state = TO_UL_CXL_CACHE;
					end else if (i_pcie_tx_done) begin
						next_to_ul_state = TO_UL_PCIE;
					end else if (i_cxl_io_tx_done) begin
						next_to_ul_state = TO_UL_CXL_IO;
					end else if (i_cxl_mem_tx_done) begin
						next_to_ul_state = TO_UL_CXL_MEM;
					end
				end
				2'b10: begin
					if (i_cxl_mem_tx_done) begin
						next_to_ul_state = TO_UL_CXL_MEM;
					end else if (i_cxl_cache_tx_done) begin
						next_to_ul_state = TO_UL_CXL_CACHE;
					end else if (i_pcie_tx_done) begin
						next_to_ul_state = TO_UL_PCIE;
					end else if (i_cxl_io_tx_done) begin
						next_to_ul_state = TO_UL_CXL_IO;
					end
				end
				2'b11: begin
					if (i_cxl_io_tx_done) begin
						next_to_ul_state = TO_UL_CXL_IO;
					end else if (i_cxl_mem_tx_done) begin
						next_to_ul_state = TO_UL_CXL_MEM;
					end else if (i_cxl_cache_tx_done) begin
						next_to_ul_state = TO_UL_CXL_CACHE;
					end else if (i_pcie_tx_done) begin
						next_to_ul_state = TO_UL_PCIE;
					end
				end
			endcase
		end

		TO_UL_PCIE: begin
			if (i_pcie_tx_done && i_pcie_tx_eop && ul_tx_valid) begin
				next_to_ul_state = TO_UL_IDLE;
			end
		end
		TO_UL_CXL_IO: begin
			if (i_cxl_io_tx_done && ul_tx_valid) begin
				next_to_ul_state = TO_UL_IDLE;
			end
		end
		TO_UL_CXL_MEM: begin
			if (i_cxl_mem_tx_done && ul_tx_valid) begin
				next_to_ul_state = TO_UL_IDLE;
			end
		end
		TO_UL_CXL_CACHE: begin
			if (i_cxl_cache_tx_done && ul_tx_valid) begin
				next_to_ul_state = TO_UL_IDLE;
			end
		end
	endcase
end

always_comb begin
	ul_tx_pld           = '0;
    ul_tx_header        = '0;
    ul_tx_done          = 1'b0;
    i_pcie_tx_valid     = 1'b0;
    i_cxl_io_tx_valid   = 1'b0;
    i_cxl_mem_tx_valid  = 1'b0;
    i_cxl_cache_tx_valid= 1'b0;

	case (current_to_ul_state)
		TO_UL_PCIE: begin
			ul_tx_pld[255:0] = i_pcie_tx_pld;
			ul_tx_header.protocol_id = PROTOCOL_PCIE;
			ul_tx_header.raw_header = i_pcie_tx_header;
			ul_tx_done = i_pcie_tx_done;
			i_pcie_tx_valid = ul_tx_valid;
		end
		TO_UL_CXL_IO: begin
			ul_tx_pld = i_cxl_io_tx_pld;
			ul_tx_header.protocol_id = PROTOCOL_CXL_IO;
			ul_tx_header.raw_header = i_cxl_io_tx_header;
			ul_tx_done = i_cxl_io_tx_done;
			i_cxl_io_tx_valid = ul_tx_valid;
	
		end
		TO_UL_CXL_MEM: begin
			ul_tx_pld = i_cxl_mem_tx_pld;
			ul_tx_header.protocol_id = PROTOCOL_CXL_MEM;
			ul_tx_header.raw_header = i_cxl_mem_tx_header;
			ul_tx_done = i_cxl_mem_tx_done;
			i_cxl_mem_tx_valid = ul_tx_valid;
		end
		TO_UL_CXL_CACHE: begin
			ul_tx_pld = i_cxl_cache_tx_pld;
			ul_tx_header.protocol_id = PROTOCOL_CXL_CACHE;
			ul_tx_header.raw_header = i_cxl_cache_tx_header;
			ul_tx_done = i_cxl_cache_tx_done;
			i_cxl_cache_tx_valid = ul_tx_valid;
		end
	endcase
end



endmodule : ucie_protocol_wrapper
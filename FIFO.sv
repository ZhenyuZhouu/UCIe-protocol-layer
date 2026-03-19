module FIFO
#(
    parameter B = 256,
    parameter W = 256
)
(
    input logic         clk,
    input logic         rst_n,
    input logic         wr,
    input logic         rd,
    input logic[B-1:0]  w_data,
    output logic        full,
    output logic        empty,
    output logic [B-1:0] r_data
);
	int				w_data_ptr_reg = 0;
	int				w_data_ptr_next = 0;
	int				w_data_ptr_succ = 0;
	int 			r_data_ptr_reg = 0;
	int 			r_data_ptr_next = 0;
	int 			r_data_ptr_succ = 0;
	logic [B-1:0]	data_array[W-1:0];
	
	logic			full_reg;
	logic			full_next;
	logic			empty_reg;
	logic			empty_next;
	logic			wr_en;
	logic [1:0]		state;
	
	//data registers
	always_ff @(posedge clk or negedge rst_n) begin
		if (!rst_n) begin
			for(int i=0;i<B;i++) 
				data_array[i] <= '0;
		end else if (wr_en) begin
			data_array[w_data_ptr_reg] <= w_data;
		end
	end
	
	//comb circuit
	always_comb begin
		//read data
		//r_data = data_array[r_data_ptr_reg];
		//ptr_succ adder
		w_data_ptr_succ = (w_data_ptr_succ < W) ? 0 : (w_data_ptr_reg + 1);
		r_data_ptr_succ = (r_data_ptr_succ < W) ? 0 : (r_data_ptr_succ + 1);;
		
		wr_en = (wr && (!full_reg));
		state = {wr,rd};
		full = full_reg;
		empty = empty_reg;
	end
	
	always_ff @(posedge clk) begin
		r_data <= data_array[r_data_ptr_reg];
	end

	
	//ptr reg
	always_ff @(posedge clk or negedge rst_n) begin
		if (!rst_n) begin
			w_data_ptr_reg <= 0;
			r_data_ptr_reg <= 0;
			full_reg <= 1'b0;
			empty_reg <= 1'b1;
		end else begin
			w_data_ptr_reg <= w_data_ptr_next;
			r_data_ptr_reg <= r_data_ptr_next;
			full_reg <= full_next;
			empty_reg <= empty_next;
		end 
	end
	
	//state detection
	always_ff @(posedge clk or negedge rst_n) begin
		w_data_ptr_next <= w_data_ptr_reg;
		r_data_ptr_next <= r_data_ptr_reg;
		full_next <= full_reg;
		empty_next <= empty_reg;
		case (state)
			//2'b00:			//stay
			2'b01: begin			//read only
				if (!empty_reg) begin
					r_data_ptr_next <= r_data_ptr_succ;
					full_next <= 1'b0;
					if (r_data_ptr_succ == w_data_ptr_reg) begin
						empty_next <= 1'b1;
					end
				end
			end
			2'b10: begin			//write only
				if (!full_reg) begin
					w_data_ptr_next <= w_data_ptr_succ;
					empty_next <= 1'b0;
					if (w_data_ptr_succ == r_data_ptr_reg) begin
						full_next <= 1'b1;
					end
				end
			end
			default: begin
				w_data_ptr_next <= w_data_ptr_succ;
				r_data_ptr_next <= r_data_ptr_succ;
			end
		endcase
	end

endmodule
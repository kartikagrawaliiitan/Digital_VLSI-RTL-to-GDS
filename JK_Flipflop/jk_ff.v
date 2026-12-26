module jk_ff (
	input preset,
	input clk,
	input j,k,
	output reg q,
	output qn
	);
	
	assign qn = ~q;
	always @(posedge clk or posedge preset)begin
	if(preset)
	q <= 1'b1;        // Resest
	else begin
	case ({j, k})
		2'b00: q<= q;     // Hold
		2'b01: q<= 1'b0;     // reset
		2'b10: q<= 1'b1;      // Set
		2'b11: q<= ~q;      // Toggle
		endcase
	end
	end
	endmodule
	

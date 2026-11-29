// Calcula operaciones aritméticas y lógicas de 32 bits y señala si el resultado es cero.
// Entrega el resultado en ALUOut. Zero se activa cuando el resultado vale cero.

module MIPSALU(
	// ALUctl selecciona la operacion. A y B son operandos de 32 bits.
	input [3:0]ALUctl,
	input [31:0]A,
	input [31:0]B,
	// Resultado combinacional y bandera de resultado cero.
	output reg [31:0]ALUOut,
	output Zero	
);

// Activar Zero cuando los 32 bits del resultado valen cero.
assign Zero = (ALUOut==0);
always @*
	begin
		// Seleccionar AND, OR, suma, resta, comparacion o NOR segun ALUctl.
		case(ALUctl)
			4'd0: ALUOut <= A & B;
			4'd1: ALUOut <= A | B;
			4'd2: ALUOut <= A + B;
			4'd6: ALUOut <= A - B;
			4'd7: ALUOut <= A<B?1:0;
			4'd12: ALUOut <= ~(A | B);
			// Entregar cero para los codigos de operacion restantes.
			default: ALUOut <= 0;
		endcase
	end

endmodule  
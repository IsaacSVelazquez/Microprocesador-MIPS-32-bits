// Traduce ALUOp en una operación de ALU y verifica funct y shamt en las instrucciones de tipo R.
// Valid indica si la combinacion de campos de la instruccion esta soportada.
module ALUControl(
    // Entradas del control principal y campos de la instruccion.
    input [1:0] ALUOp,
    input [5:0] Funct,
    input [4:0] Shamt,
    // Codigo de cuatro bits para la ALU y bandera de decodificacion valida.
    output reg [3:0] ALUOperation,
    output reg Valid
);
    // La decodificacion es combinacional. La operacion por defecto es suma.
    always @* begin
        ALUOperation = 4'd2;
        Valid = 1;
        // El codigo principal distingue suma, resta, OR inmediato y formato R.
        case (ALUOp)
            2'b00: ALUOperation = 4'd2;
            2'b01: ALUOperation = 4'd6;
            2'b11: ALUOperation = 4'd1;
            2'b10: begin
                // Las operaciones de formato R implementadas requieren Shamt igual a cero.
                if (Shamt != 0) Valid = 0;
                // Funct selecciona la operacion especifica del formato R.
                case (Funct)
                    6'h21: ALUOperation = 4'd2;
                    6'h23: ALUOperation = 4'd6;
                    6'h24: ALUOperation = 4'd0;
                    6'h25: ALUOperation = 4'd1;
                    6'h2a: ALUOperation = 4'd7;
                    default: Valid = 0;
                endcase
            end
            default: Valid = 0;
        endcase
    end
endmodule

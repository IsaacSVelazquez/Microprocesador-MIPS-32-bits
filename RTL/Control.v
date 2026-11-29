// Decodifica el opcode y habilita las señales de escritura, memoria y salto.
// RegDst, ALUSrc y MemtoReg seleccionan datos. Branch y Jump seleccionan el siguiente PC.
module Control(
    // Opcode corresponde a los seis bits superiores de la instruccion.
    input [5:0] Opcode,
    // Salidas de seleccion, acceso a memoria y escritura en registros.
    output reg RegDst, ALUSrc, ZeroExtend, MemtoReg, RegWrite,
    output reg MemRead, MemWrite, Branch, Jump, Valid,
    // ALUOp indica a ALUControl como decodificar la operacion.
    output reg [1:0] ALUOp
);
    always @* begin
        // Valores seguros por defecto. Las escrituras y los saltos empiezan deshabilitados.
        RegDst = 0;
        ALUSrc = 0;
        ZeroExtend = 0;
        MemtoReg = 0;
        RegWrite = 0;
        MemRead = 0;
        MemWrite = 0;
        Branch = 0;
        Jump = 0;
        Valid = 1;
        ALUOp = 2'b00;
        // Cada opcode habilita las senales que requiere su instruccion.
        case (Opcode)
            6'h00: begin RegDst = 1; RegWrite = 1; ALUOp = 2'b10; end
            6'h09: begin ALUSrc = 1; RegWrite = 1; end
            6'h0d: begin
                ALUSrc = 1;
                ZeroExtend = 1;
                RegWrite = 1;
                ALUOp = 2'b11;
            end
            6'h23: begin ALUSrc = 1; MemtoReg = 1; RegWrite = 1; MemRead = 1; end
            6'h2b: begin ALUSrc = 1; MemWrite = 1; end
            6'h04: begin Branch = 1; ALUOp = 2'b01; end
            6'h02: Jump = 1;
            // Los opcodes desconocidos se reportan al secuenciador mediante Valid.
            default: Valid = 0;
        endcase
    end
endmodule

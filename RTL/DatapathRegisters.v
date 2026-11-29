// Conserva la instrucción, su dirección, los operandos y los resultados entre etapas.
// IR guarda la instruccion, ALUOut el resultado de la ALU y MDR el dato leido de la RAM.
module DatapathRegisters(
    // El secuenciador habilita cada grupo de registros por separado.
    input Clk, Reset, IRWrite, OperandsWrite, ALUOutWrite, MDRWrite,
    // Valores de entrada que provienen de la ROM, el banco, la ALU y la RAM.
    input [31:0] Instruction, PCValue, ReadData1, ReadData2, ALUResult,
    input [31:0] NextPC, MemoryReadData,
    // Valores que se conservan para las etapas posteriores.
    output reg [31:0] IR, InstructionPC, OperandA, OperandB, ALUOut, PendingPC, MDR
);
    always @(posedge Clk) begin
        // Limpiar todos los registros intermedios en el flanco de subida.
        if (Reset) begin
            IR <= 0;
            InstructionPC <= 0;
            OperandA <= 0;
            OperandB <= 0;
            ALUOut <= 0;
            PendingPC <= 0;
            MDR <= 0;
        end else begin
            // Guardar juntos la instruccion y la direccion de la que se obtuvo.
            if (IRWrite) begin IR <= Instruction; InstructionPC <= PCValue; end
            // Guardar las dos lecturas del banco de registros.
            if (OperandsWrite) begin OperandA <= ReadData1; OperandB <= ReadData2; end
            // Guardar el resultado de ejecucion y el siguiente PC calculado.
            if (ALUOutWrite) begin ALUOut <= ALUResult; PendingPC <= NextPC; end
            // Guardar la palabra leida de la RAM para escribirla en el banco.
            if (MDRWrite) MDR <= MemoryReadData;
        end
    end
endmodule

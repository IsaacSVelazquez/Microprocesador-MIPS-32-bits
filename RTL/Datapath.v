// Prepara los operandos de la ALU, el dato de escritura y la dirección del siguiente PC.
// Selecciona el dato que vuelve al banco de registros y forma las direcciones de salto.
module Datapath(
    // Instruccion y valores guardados por las etapas anteriores.
    input [31:0] Instruction, InstructionPC, OperandA, OperandB, ALUOut, MDR,
    input [3:0] ALUOperation,
    // Selectores de los multiplexores y resultado de la comparacion con cero.
    input RegDst, ALUSrc, ZeroExtend, MemtoReg, Branch, Jump, Zero,
    // Indices del banco de registros y valores calculados por la ruta de datos.
    output [4:0] Rs, Rt, WriteRegister,
    output [31:0] ALUInputA, ALUInputB, WriteData, NextPC
);
    wire [31:0] SignExtended, ExtendedImmediate, PCPlus4, BranchAddress, JumpAddress;
    // Extraer los indices de los dos registros fuente.
    assign Rs = Instruction[25:21];
    assign Rt = Instruction[20:16];
    wire [31:0] SelectedRegister, SelectedOperandB, BranchNextPC;
    // RegDst elige entre Rt y Rd como registro destino.
    MUX u_RegDstMUX(.Input0({27'd0, Rt}), .Input1({27'd0, Instruction[15:11]}),
                    .Select(RegDst), .Result(SelectedRegister));
    assign WriteRegister = SelectedRegister[4:0];
    // Replicar el bit de signo del inmediato para formar un valor de 32 bits.
    assign SignExtended = {{16{Instruction[15]}}, Instruction[15:0]};
    // Elegir entre extension de signo y extension con ceros para ORI.
    MUX u_ExtendMUX(.Input0(SignExtended), .Input1({16'd0, Instruction[15:0]}),
                    .Select(ZeroExtend), .Result(ExtendedImmediate));
    // Seleccionar el segundo operando de la ALU.
    MUX u_ALUSrcMUX(.Input0(OperandB), .Input1(ExtendedImmediate),
                    .Select(ALUSrc), .Result(SelectedOperandB));
    // Para SLT, invertir el bit de signo preserva el orden con signo al comparar sin signo.
    wire [31:0] SLTMask = (ALUOperation == 4'd7) ? 32'h80000000 : 32'd0;
    assign ALUInputA = OperandA ^ SLTMask;
    assign ALUInputB = SelectedOperandB ^ SLTMask;
    // MemtoReg selecciona el valor que se escribira en el banco.
    MUX u_MemtoRegMUX(.Input0(ALUOut), .Input1(MDR),
                      .Select(MemtoReg), .Result(WriteData));
    // Calcular la direccion secuencial y los destinos relativos y absolutos.
    assign PCPlus4 = InstructionPC + 32'd4;
    assign BranchAddress = PCPlus4 + (SignExtended << 2);
    assign JumpAddress = {PCPlus4[31:28], Instruction[25:0], 2'b00};
    // Un branch tomado requiere Branch y Zero. Jump tiene prioridad.
    MUX u_BranchMUX(.Input0(PCPlus4), .Input1(BranchAddress),
                    .Select(Branch && Zero), .Result(BranchNextPC));
    // Si Jump vale uno, usar el destino de salto absoluto.
    MUX u_JumpMUX(.Input0(BranchNextPC), .Input1(JumpAddress),
                  .Select(Jump), .Result(NextPC));
endmodule

// Integra el procesador multiciclo y expone el PC, el estado y el código de error.
// Conecta el PC, las memorias, el banco de registros, la ALU y las unidades de control.
module mips32(
    // Entradas de sincronizacion y salidas para observar el avance del procesador.
    input Clk, Reset,
    output Halted,
    output [1:0] ErrorCode,
    output [2:0] State,
    output [31:0] PCValue
);
    // Buses para la instruccion y las direcciones de busqueda, ejecucion y escritura.
    wire [31:0] Instruction, IR, InstructionPC, NextPC, PendingPC;
    wire [31:0] ReadData1, ReadData2, OperandA, OperandB, ALUInputA, ALUInputB, ALUResult;
    wire [31:0] ALUOut, MemoryReadData, MDR, WriteData;
    // Indices del banco y codigos de operacion de la ALU.
    wire [4:0] Rs, Rt, WriteRegister;
    wire [1:0] ALUOp;
    wire [3:0] ALUOperation;
    // Banderas de validez y senales de control y escritura.
    wire ROMValid, OpcodeValid, ALUValid, AddressValid, Zero;
    wire RegDst, ALUSrc, ZeroExtend, MemtoReg, RegWrite;
    wire MemRead, MemWrite, Branch, Jump;
    wire IRWrite, OperandsWrite, ALUOutWrite, MDRWrite;
    wire MemoryReadEnable, MemoryWriteEnable, RegisterWriteEnable, PCWrite;

    // Mantener la direccion actual y actualizarla cuando PCWrite se activa.
    PC u_PC(
        .Clk(Clk), .Reset(Reset), .Enable(PCWrite),
        .NextPC(PendingPC), .PCValue(PCValue)
    );
    // Buscar en la ROM la instruccion indicada por PCValue.
    ROM u_ROM(.PCValue(PCValue), .Instruction(Instruction), .Valid(ROMValid));

    // Leer los operandos fuente y escribir el resultado en el registro destino.
    Registers u_Registers(
        .Clk(Clk), .Reset(Reset), .WriteEnable(RegisterWriteEnable), .Rs(Rs), .Rt(Rt),
        .WriteRegister(WriteRegister), .WriteData(WriteData), .ReadData1(ReadData1), .ReadData2(ReadData2)
    );
    // Decodificar el opcode de la instruccion capturada en IR.
    Control u_Control(
        .Opcode(IR[31:26]), .RegDst(RegDst), .ALUSrc(ALUSrc), .ZeroExtend(ZeroExtend),
        .MemtoReg(MemtoReg), .RegWrite(RegWrite), .MemRead(MemRead),
        .MemWrite(MemWrite), .Branch(Branch), .Jump(Jump), .Valid(OpcodeValid),
        .ALUOp(ALUOp)
    );
    // Elegir el codigo ALUctl a partir de ALUOp y los campos de IR.
    ALUControl u_ALUControl(
        .ALUOp(ALUOp), .Funct(IR[5:0]), .Shamt(IR[10:6]),
        .ALUOperation(ALUOperation), .Valid(ALUValid)
    );
    // Ejecutar la operacion y generar la bandera Zero.
    MIPSALU u_ALU(.ALUctl(ALUOperation), .A(ALUInputA), .B(ALUInputB),
              .ALUOut(ALUResult), .Zero(Zero));

    // Seleccionar operandos y calcular el siguiente PC y el dato de escritura.
    Datapath u_Datapath(
        .Instruction(IR), .InstructionPC(InstructionPC), .OperandA(OperandA), .OperandB(OperandB),
        .ALUOperation(ALUOperation), .ALUOut(ALUOut), .MDR(MDR), .RegDst(RegDst), .ALUSrc(ALUSrc),
        .ZeroExtend(ZeroExtend), .MemtoReg(MemtoReg), .Branch(Branch), .Jump(Jump),
        .Zero(Zero), .Rs(Rs), .Rt(Rt), .WriteRegister(WriteRegister),
        .ALUInputA(ALUInputA), .ALUInputB(ALUInputB), .WriteData(WriteData),
        .NextPC(NextPC)
    );
    // Usar ALUOut como direccion de datos y OperandB como dato de almacenamiento.
    RAM u_RAM(.Clk(Clk), .ReadEnable(MemoryReadEnable), .WriteEnable(MemoryWriteEnable),
            .Address(ALUOut), .WriteData(OperandB), .Valid(AddressValid),
            .ReadData(MemoryReadData));

    // Conservar los valores que se necesitan al pasar de una etapa a otra.
    DatapathRegisters u_DatapathRegisters(
        .Clk(Clk), .Reset(Reset), .IRWrite(IRWrite), .OperandsWrite(OperandsWrite),
        .ALUOutWrite(ALUOutWrite), .MDRWrite(MDRWrite), .Instruction(Instruction),
        .PCValue(PCValue), .ReadData1(ReadData1), .ReadData2(ReadData2),
        .ALUResult(ALUResult), .NextPC(NextPC),
        .MemoryReadData(MemoryReadData), .IR(IR), .InstructionPC(InstructionPC), .OperandA(OperandA), .OperandB(OperandB),
        .ALUOut(ALUOut), .PendingPC(PendingPC), .MDR(MDR)
    );
    // Activar las escrituras en la etapa correcta y reportar las detenciones.
    Sequencer u_Sequencer(
        .Clk(Clk), .Reset(Reset), .ROMValid(ROMValid), .OpcodeValid(OpcodeValid),
        .ALUValid(ALUValid), .AddressValid(AddressValid), .MemRead(MemRead),
        .MemWrite(MemWrite), .RegWrite(RegWrite), .IRWrite(IRWrite),
        .OperandsWrite(OperandsWrite), .ALUOutWrite(ALUOutWrite), .MDRWrite(MDRWrite),
        .MemoryReadEnable(MemoryReadEnable), .MemoryWriteEnable(MemoryWriteEnable),
        .RegisterWriteEnable(RegisterWriteEnable), .PCWrite(PCWrite),
        .Halted(Halted), .State(State), .ErrorCode(ErrorCode)
    );
endmodule
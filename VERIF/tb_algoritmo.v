`timescale 1ns/1ps
module tb_algoritmo;
    reg Clk = 0;
    reg Reset = 1;
    wire Halted;
    wire [1:0] ErrorCode;
    wire [2:0] State;
    wire [31:0] PCValue;

    always #5 Clk = ~Clk;

    mips32 cpu (
        .Clk(Clk),
        .Reset(Reset),
        .Halted(Halted),
        .ErrorCode(ErrorCode),
        .State(State),
        .PCValue(PCValue)
    );

    // Sobreescribe el tamaño de memoria para el programa de 18 instrucciones (72 bytes)
    defparam cpu.u_ROM.ProgramBytes = 72;
    defparam cpu.u_RAM.DataWords = 16;

    initial begin
        #1;
        $readmemh("programa_algoritmo.txt", cpu.u_ROM.Memory);
        $readmemh("datos_algoritmo.txt", cpu.u_RAM.Memory);

        #20 Reset = 0;

        // Espera a que el programa llegue al salto
        wait ((PCValue == 32'h00000044 && State == 3'd4) || Halted == 1'b1);
        #20;

        $display("=== RESULTADO ALGORITMO FRECUENCIA ===");
        $display("PC final        = 0x%08h (%0d)", PCValue, PCValue);
        $display("N ($s0)         = %0d", cpu.u_Registers.RegisterFile[16]);
        $display("X ($s1)         = %0d", $signed(cpu.u_Registers.RegisterFile[17]));
        $display("Frecuencia ($s2)= %0d", cpu.u_Registers.RegisterFile[18]);
        $display("RAM[2] (Dir 8)  = %0d (0x%08h)", cpu.u_RAM.Memory[2], cpu.u_RAM.Memory[2]);
        $display("ErrorCode       = %0d | Halted = %b", ErrorCode, Halted);
        $stop;
    end
endmodule
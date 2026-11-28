// Banco de pruebas del programa principal y de tres casos de error.
// Comprueba los registros, la memoria, los codigos de error y el reset. Imprime PASS o FAIL y pausa con $stop.
`timescale 1ns/1ps
module tb_mips32;
    // Reloj inicialmente bajo y reset activo al iniciar la simulacion.
    reg Clk = 0;
    reg Reset = 1;
    reg [31:0] ROMTestAddress = 0;
    // Senales que se observan de la CPU principal y las tres instancias de prueba.
    wire Halted, LoadHalted, StoreHalted, IllegalHalted, ROMValid;
    wire [1:0] ErrorCode, LoadError, StoreError, IllegalError;
    wire [31:0] PCValue, LoadPC, StorePC, IllegalPC, ROMTestInstruction;
    reg [31:0] RAMTestAddress = 0;
    reg RAMTestRead = 1;
    wire RAMTestValid;
    wire [31:0] RAMTestData;
    integer ChecksPassed = 0;
    integer i;

    // Invertir el reloj cada 5 ns para obtener un periodo de 10 ns.
    always #5 Clk = ~Clk;

    // Instancia que ejecuta el programa principal.
    mips32 cpu(.Clk(Clk), .Reset(Reset), .Halted(Halted), .ErrorCode(ErrorCode), .PCValue(PCValue));

    // Probar una carga fuera de la RAM.
    mips32 carga(.Clk(Clk), .Reset(Reset), .Halted(LoadHalted), .ErrorCode(LoadError), .PCValue(LoadPC));

    // Probar una escritura desalineada despues de una escritura valida.
    mips32 almacen(.Clk(Clk), .Reset(Reset), .Halted(StoreHalted), .ErrorCode(StoreError), .PCValue(StorePC));

    // Probar una instruccion que el decodificador no soporta.
    mips32 ilegal(.Clk(Clk), .Reset(Reset), .Halted(IllegalHalted),
           .ErrorCode(IllegalError), .PCValue(IllegalPC));

    // ROM independiente para verificar orden de bytes, rango y alineacion.
    ROM rom(.PCValue(ROMTestAddress), .Instruction(ROMTestInstruction), .Valid(ROMValid));

    // RAM independiente para comprobar el rango y la habilitacion de lectura.
    RAM ram(.Clk(Clk), .ReadEnable(RAMTestRead), .WriteEnable(1'b0),
            .Address(RAMTestAddress), .WriteData(32'd0),
            .Valid(RAMTestValid), .ReadData(RAMTestData));

    // Comparar incluyendo bits desconocidos y pausar si los valores difieren.
    task comprobar;
        input [31:0] actual, esperado;
        input [255:0] nombre;
        begin
            if (actual !== esperado) begin
                $display("FAIL %0s esperado=%08h actual=%08h", nombre, esperado, actual);
                $stop;
            end else begin
                ChecksPassed = ChecksPassed + 1;
            end
        end
    endtask

    initial begin
        // Sustituir los primeros bytes de cada ROM de prueba tras la carga inicial.
        #1;
        $readmemh("carga_invalida.txt", carga.u_ROM.Memory, 0, 7);
        $readmemh("almacen_invalido.txt", almacen.u_ROM.Memory, 0, 11);
        $readmemh("ilegal.txt", ilegal.u_ROM.Memory, 0, 3);
        comprobar(ROMTestInstruction, 32'h24080005, "ROM big-endian");
        ROMTestAddress = 2;
        #1 comprobar(ROMValid, 0, "ROM desalineada");
        ROMTestAddress = 96;
        #1 comprobar(ROMValid, 0, "ROM fuera de rango");


        // Probar la ultima instruccion y los limites de la RAM.
        ROMTestAddress = 92;
        #1;
        comprobar(ROMValid, 1, "ROM ultima direccion valida");
        comprobar(ROMTestInstruction, 32'h8c170000, "ROM ultima instruccion");
        $display("ROM: primera=24080005 ultima=%08h", ROMTestInstruction);
        comprobar(RAMTestData, 32'h12345678, "RAM primera palabra");
        RAMTestAddress = 12;
        #1;
        comprobar(RAMTestValid, 1, "RAM ultima direccion valida");
        comprobar(RAMTestData, 0, "RAM ultima palabra inicial");
        RAMTestAddress = 16;
        #1;
        comprobar(RAMTestValid, 0, "RAM primera direccion fuera de rango");
        RAMTestAddress = 2;
        #1;
        comprobar(RAMTestValid, 0, "RAM direccion desalineada");
        RAMTestAddress = 0;
        RAMTestRead = 0;
        #1;
        comprobar(RAMTestValid, 1, "RAM direccion valida sin lectura");
        comprobar(RAMTestData, 0, "RAM lectura deshabilitada");
        $display("RAM: limites, alineacion y habilitacion comprobados");
        // Completar el reset inicial antes de verificar el banco de registros.
        #12; // t = 20 ns, despues de dos flancos ascendentes con reset activo.
        comprobar(PCValue, 0, "PC de reset");
        for (i = 0; i < 32; i = i + 1)
            comprobar(cpu.u_Registers.RegisterFile[i], 0, "banco en reset");
        Reset = 0;
        #1;
        comprobar({31'd0, Reset}, 0, "reset debe bajar a 0 a los 20 ns");
        $display("INFO reset liberado: t=%0t", $time);

        // Esperar a que terminen el programa principal y los tres casos de error.
        wait (Halted && LoadHalted && StoreHalted && IllegalHalted);
        repeat (3) @(negedge Clk);
        // Verificar el fin del programa y los resultados de los registros y la RAM.
        comprobar(ErrorCode, 1, "fin por rango de ROM");
        comprobar(PCValue, 96, "PC al final");
        comprobar(cpu.u_Registers.RegisterFile[0], 0, "$zero");
        comprobar(cpu.u_Registers.RegisterFile[8], 5, "addi");
        comprobar(cpu.u_Registers.RegisterFile[9], 32'hffffffff, "addi signo");
        comprobar(cpu.u_Registers.RegisterFile[10], 4, "add modulo 2^32");
        comprobar(cpu.u_Registers.RegisterFile[11], 32'hfffffffb, "sub modulo 2^32");
        comprobar(cpu.u_Registers.RegisterFile[12], 1, "and");
        comprobar(cpu.u_Registers.RegisterFile[13], 5, "or");
        comprobar(cpu.u_Registers.RegisterFile[14], 1, "slt verdadero");
        comprobar(cpu.u_Registers.RegisterFile[15], 0, "slt falso");
        comprobar(cpu.u_Registers.RegisterFile[16], 32'h8001, "ori cero");
        comprobar(cpu.u_RAM.Memory[1], 32'h8001, "sw desplazamiento negativo");
        comprobar(cpu.u_Registers.RegisterFile[18], 32'h8001, "lw desplazamiento negativo");
        comprobar(cpu.u_Registers.RegisterFile[19], 0, "beq sin ranura");
        comprobar(cpu.u_Registers.RegisterFile[20], 0, "beq falso y bucle hacia atras");
        comprobar(cpu.u_Registers.RegisterFile[21], 0, "j sin ranura");
        comprobar(cpu.u_Registers.RegisterFile[22], 1, "destino de j");

        comprobar(cpu.u_Registers.RegisterFile[23], 32'h12345678, "lw desde datos");

        $display("ALU: add=%08h sub=%08h and=%08h or=%08h",
                 cpu.u_Registers.RegisterFile[10], cpu.u_Registers.RegisterFile[11],
                 cpu.u_Registers.RegisterFile[12], cpu.u_Registers.RegisterFile[13]);
        $display("ALU: slt verdadero=%0d falso=%0d ori=%08h",
                 cpu.u_Registers.RegisterFile[14], cpu.u_Registers.RegisterFile[15],
                 cpu.u_Registers.RegisterFile[16]);
        $display("Memoria: RAM[1]=%08h $18=%08h $23=%08h",
                 cpu.u_RAM.Memory[1], cpu.u_Registers.RegisterFile[18],
                 cpu.u_Registers.RegisterFile[23]);
        $display("Saltos: $19=%0d $20=%0d $21=%0d $22=%0d PC final=%0d",
                 cpu.u_Registers.RegisterFile[19], cpu.u_Registers.RegisterFile[20],
                 cpu.u_Registers.RegisterFile[21], cpu.u_Registers.RegisterFile[22], PCValue);

        // Verificar que los casos de error se detengan en la instruccion esperada.
        comprobar(LoadError, 3, "lw fuera de rango");
        comprobar(LoadPC, 4, "PC de lw invalido");
        comprobar(carga.u_Registers.RegisterFile[8], 77, "lw invalido sin escritura");
        comprobar(StoreError, 3, "sw desalineado");
        comprobar(StorePC, 8, "PC de sw invalido");
        comprobar(almacen.u_RAM.Memory[0], 77, "sw invalido sin escritura");
        comprobar(IllegalError, 2, "funct ilegal");
        comprobar(IllegalPC, 0, "PC de instruccion ilegal");

        $display("Errores: lw=%0d (PC=%0d), sw=%0d (PC=%0d), ilegal=%0d (PC=%0d)",
                 LoadError, LoadPC, StoreError, StorePC, IllegalError, IllegalPC);

        // Aplicar un segundo reset para comprobar la recuperacion del procesador.
        Reset = 1;
        @(negedge Clk);
        comprobar(Halted, 0, "reset libera detencion");
        comprobar(ErrorCode, 0, "reset borra error");
        comprobar(PCValue, 0, "reset reinicia PC");
        comprobar(cpu.u_Registers.RegisterFile[22], 0, "reset reinicia banco");
        comprobar(cpu.u_DatapathRegisters.IR, 0, "reset limpia IR");
        comprobar(cpu.u_RAM.Memory[1], 32'h8001, "reset conserva la RAM");
        $display("Reset: PC, IR y registros reiniciados. RAM[1]=%08h", cpu.u_RAM.Memory[1]);
        $display("Comprobaciones correctas: %0d", ChecksPassed);
        $display("PASS mips32");
        $stop;
    end

    initial begin
        // Mostrar el estado de cada instancia si alguna no se detiene.
        #3000;
        $display("FAIL tiempo de espera: clk=%b reset=%b", Clk, Reset);
        $display("cpu: detenido=%b estado=%0d pc=%08h error=%b ir=%08h",
                 Halted, cpu.State, PCValue, ErrorCode, cpu.IR);
        $display("carga: detenido=%b estado=%0d pc=%08h error=%b ir=%08h",
                 LoadHalted, carga.State, LoadPC, LoadError, carga.IR);
        $display("almacen: detenido=%b estado=%0d pc=%08h error=%b ir=%08h",
                 StoreHalted, almacen.State, StorePC, StoreError, almacen.IR);
        $display("ilegal: detenido=%b estado=%0d pc=%08h error=%b ir=%08h",
                 IllegalHalted, ilegal.State, IllegalPC, IllegalError, ilegal.IR);
        $stop;
    end
endmodule

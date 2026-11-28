// Memoria de instrucciones de 96 bytes, inicializada desde programa.txt.
// Agrupa cuatro bytes en orden big-endian. Valid verifica la alineacion y el rango de PCValue.
module ROM(
    // PCValue es una direccion en bytes.
    input [31:0] PCValue,
    output reg [31:0] Instruction,
    output Valid
);
    // El arreglo guarda un byte por entrada del archivo del programa.
    localparam integer ProgramBytes = 96;
    reg [7:0] Memory [0:ProgramBytes-1];

    // Cargar los bytes hexadecimales al iniciar la simulacion.
    initial $readmemh("programa.txt", Memory);

    // Comprobar que el PC esta alineado y que caben los cuatro bytes de la instruccion.
    assign Valid = (PCValue[1:0] == 2'b00)
                   && (PCValue <= ProgramBytes - 4);

    // Concatenar los cuatro bytes, con el de menor direccion como el mas significativo.
    always @* begin
        Instruction = 32'd0;
        if (Valid)
            Instruction = {Memory[PCValue], Memory[PCValue+32'd1],
                           Memory[PCValue+32'd2], Memory[PCValue+32'd3]};
    end
endmodule

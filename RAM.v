// Memoria de datos de cuatro palabras de 32 bits, inicializada desde datos.txt.
// Valida el rango y la alineacion de Address. La lectura es combinacional y la escritura es sincrona.
module RAM(
    // Habilitaciones de acceso, direccion en bytes y dato a almacenar.
    input Clk, ReadEnable, WriteEnable,
    input [31:0] Address, WriteData,
    // Bandera de direccion valida y dato entregado en una lectura.
    output Valid,
    output reg [31:0] ReadData
);
    // Una entrada del arreglo por cada palabra del archivo de datos.
    localparam integer DataWords = 4;
    reg [31:0] Memory [0:DataWords-1];
    // Dividir la direccion de byte entre cuatro para obtener el indice de palabra.
    wire [29:0] WordIndex = Address[31:2];
    // Exigir alineacion de cuatro bytes y un indice dentro de la RAM.
    assign Valid = (Address[1:0] == 2'b00) && (WordIndex < DataWords);

    // Cargar las palabras hexadecimales al iniciar la simulacion.
    initial $readmemh("datos.txt", Memory);

    // Entregar la palabra seleccionada solo cuando la lectura esta habilitada y es valida.
    always @* begin
        ReadData = 32'd0;
        if (ReadEnable && Valid) ReadData = Memory[WordIndex];
    end

    // Almacenar en el flanco de subida solo si la direccion es valida.
    always @(posedge Clk)
        if (WriteEnable && Valid) Memory[WordIndex] <= WriteData;
endmodule


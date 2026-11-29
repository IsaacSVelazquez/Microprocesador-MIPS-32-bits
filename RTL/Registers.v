// Ofrece dos lecturas y una escritura de registros de 32 bits y mantiene el registro cero fijo.
// El registro cero siempre se lee como cero. Reset limpia el banco en un flanco ascendente.
module Registers(
    input Clk, Reset, WriteEnable,
    // Indices de cinco bits para los dos registros fuente y el destino.
    input [4:0] Rs, Rt, WriteRegister,
    input [31:0] WriteData,
    output [31:0] ReadData1, ReadData2
);
    // Arreglo de valores del banco de registros.
    reg [31:0] RegisterFile [0:31];
    // Indice del bucle que limpia el banco.
    integer i;

    // Lecturas combinacionales. El registro cero siempre entrega cero.
    assign ReadData1 = (Rs == 0) ? 32'd0 : RegisterFile[Rs];
    assign ReadData2 = (Rt == 0) ? 32'd0 : RegisterFile[Rt];

    always @(posedge Clk) begin
        // Inicializar los 32 registros en cero durante el reset.
        if (Reset)
            for (i = 0; i < 32; i = i + 1)
                RegisterFile[i] <= 32'd0;
        // Escribir un destino habilitado y distinto del registro cero.
        else if (WriteEnable && WriteRegister != 0)
            RegisterFile[WriteRegister] <= WriteData;
    end
endmodule

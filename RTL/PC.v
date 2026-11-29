// Guarda la dirección en bytes de la instrucción actual y la actualiza cuando se habilita la escritura.
// Con Reset se pone en cero. En un flanco ascendente con Enable carga NextPC.
module PC(
    // Reloj, reset y permiso de escritura del PC.
    input Clk, Reset, Enable,
    // Direccion calculada para la siguiente instruccion.
    input [31:0] NextPC,
    output reg [31:0] PCValue
);
    // Reset tiene prioridad sobre Enable. Sin ninguno, conservar PCValue.
    always @(posedge Clk)
        if (Reset) PCValue <= 32'd0;
        else if (Enable) PCValue <= NextPC;
endmodule

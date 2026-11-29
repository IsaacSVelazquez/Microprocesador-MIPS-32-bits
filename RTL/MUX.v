// Selecciona una de dos entradas de 32 bits mediante una señal de control.
// Select igual a 0 selecciona Input0. Select igual a 1 selecciona Input1.
module MUX(
    // Datos candidatos de 32 bits.
    input [31:0] Input0, Input1,
    // Bit que elige cual entrada aparece en Result.
    input Select,
    output [31:0] Result
);
    // Seleccion combinacional, sin reloj ni almacenamiento.
    assign Result = Select ? Input1 : Input0;
endmodule

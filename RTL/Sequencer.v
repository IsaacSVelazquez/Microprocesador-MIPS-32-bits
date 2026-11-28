// Controla las etapas de busqueda, decodificacion, ejecucion, memoria y escritura.
// Halted indica el estado STOP. ErrorCode: 0 sin error, 1 PC invalido, 2 instruccion invalida, 3 direccion de datos invalida.
module Sequencer(
    // Recibe el reloj y las banderas de validez de las unidades del procesador.
    input Clk, Reset, ROMValid, OpcodeValid, ALUValid, AddressValid,
    input MemRead, MemWrite, RegWrite,
    // Genera habilitaciones para capturar resultados y actualizar el estado visible.
    output IRWrite, OperandsWrite, ALUOutWrite, MDRWrite,
    output MemoryReadEnable, MemoryWriteEnable, RegisterWriteEnable, PCWrite,
    output Halted,
    output reg [2:0] State,
    output reg [1:0] ErrorCode
);
    // IF: buscar, ID: decodificar, EX: ejecutar, MEM: acceder, WB: escribir.
    localparam IF = 3'd0, ID = 3'd1, EX = 3'd2, MEM = 3'd3,
               WB = 3'd4, STOP = 3'd5;

    // Indicar que el procesador llego al estado de detencion.
    assign Halted = (State == STOP);
    // Capturar la instruccion solo si el PC es valido.
    assign IRWrite = !Reset && (State == IF) && ROMValid;
    // Capturar operandos si ambos decodificadores aceptan la instruccion.
    assign OperandsWrite = !Reset && (State == ID) && OpcodeValid && ALUValid;
    // Capturar el resultado de ejecucion al final de EX.
    assign ALUOutWrite = !Reset && (State == EX);
    // Habilitar accesos en MEM y guardar los datos solo con una direccion valida.
    assign MemoryReadEnable = !Reset && (State == MEM) && MemRead;
    assign MDRWrite = MemoryReadEnable && AddressValid;
    assign MemoryWriteEnable = !Reset && (State == MEM) && MemWrite && AddressValid;
    // El contador de programa se actualiza al completar la instruccion.
    assign PCWrite = !Reset && (State == WB);
    // Actualizar el registro destino solo para instrucciones que escriben.
    assign RegisterWriteEnable = PCWrite && RegWrite;

    always @(posedge Clk) begin
        // Volver a la fase de busqueda y borrar el codigo de error.
        if (Reset) begin
            State <= IF;
            ErrorCode <= 2'd0;
        end else begin
            // Avanzar de etapa o ir a STOP si falla una validacion.
            case (State)
                IF: if (ROMValid) State <= ID;
                    else begin State <= STOP; ErrorCode <= 2'd1; end
                ID: if (OpcodeValid && ALUValid) State <= EX;
                    else begin State <= STOP; ErrorCode <= 2'd2; end
                EX: if (MemRead || MemWrite) State <= MEM;
                    else State <= WB;
                MEM: if (AddressValid) State <= WB;
                     else begin State <= STOP; ErrorCode <= 2'd3; end
                WB: State <= IF;
                // Conservar STOP hasta que se active Reset.
                STOP: State <= STOP;
                default: begin State <= STOP; ErrorCode <= 2'd2; end
            endcase
        end
    end
endmodule

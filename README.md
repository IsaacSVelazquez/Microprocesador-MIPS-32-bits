# Procesador MIPS de 32 bits

Implementación multiciclo en Verilog de un subconjunto de instrucciones MIPS de 32 bits.

## Archivos del proyecto

| Archivo | Descripción |
| --- | --- |
| [mips32.v](mips32.v) | Módulo principal. Conecta la ruta de datos, las memorias, la ALU, el banco de registros y las unidades de control. Expone el PC, el estado de detención y el código de error. |
| [Control.v](Control.v) | Decodifica el código de operación y selecciona las señales de escritura, acceso a memoria, saltos y operación de la ALU. |
| [ALUControl.v](ALUControl.v) | Selecciona la operación de la ALU a partir de las señales de control y valida los campos `funct` y `shamt` de las instrucciones de tipo R. |
| [Sequencer.v](Sequencer.v) | Coordina las etapas de búsqueda, decodificación, ejecución, acceso a memoria y escritura. Detiene el procesador ante una instrucción o dirección inválida. |
| [Datapath.v](Datapath.v) | Selecciona los operandos y el dato de escritura, extiende los inmediatos y calcula el siguiente PC para la ejecución secuencial, las ramas y los saltos. |
| [DatapathRegisters.v](DatapathRegisters.v) | Conserva entre etapas la instrucción, su dirección, los operandos, el resultado de la ALU y el dato leído de la RAM. |
| [MIPSALU.v](MIPSALU.v) | Ejecuta suma, resta, AND, OR y comparación de menor que. Indica si el resultado es cero. |
| [MUX.v](MUX.v) | Multiplexor que selecciona una de dos entradas de 32 bits. |
| [PC.v](PC.v) | Almacena la dirección en bytes de la instrucción actual y la actualiza cuando recibe la habilitación de escritura. |
| [Registers.v](Registers.v) | Banco de 32 registros de 32 bits con dos puertos de lectura y uno de escritura. El registro cero permanece en cero. |
| [ROM.v](ROM.v) | Memoria de instrucciones inicializada con `programa.txt`. Agrupa cuatro bytes consecutivos en orden big-endian y valida el rango y la alineación del PC. |
| [RAM.v](RAM.v) | Memoria de datos inicializada con `datos.txt`. Almacena palabras de 32 bits y valida el rango y la alineación de cada dirección. |
| [tb_mips32.v](tb_mips32.v) | Banco de pruebas que comprueba la ejecución del programa principal, los límites de memoria, la detección de errores y el reinicio. |
| [programa.txt](programa.txt) | Imagen hexadecimal del programa principal de prueba. La ROM lee un byte por línea. |
| [datos.txt](datos.txt) | Contenido inicial de la RAM para la simulación, con una palabra hexadecimal de 32 bits por línea. |
| [carga_invalida.txt](carga_invalida.txt) | Imagen de prueba que provoca una carga `lw` fuera del rango de la RAM. |
| [almacen_invalido.txt](almacen_invalido.txt) | Imagen de prueba que ejecuta un almacenamiento válido seguido de un `sw` con dirección desalineada. |
| [ilegal.txt](ilegal.txt) | Imagen de prueba con una instrucción de tipo R cuyo campo `funct` no está soportado. |

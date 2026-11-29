# Algoritmo: Frecuencia de un valor X en un arreglo de N elementos
# Mapa de Memoria de Datos (palabras de 32 bits):
#   Dir 0  (Word 0): N (tamano del arreglo)
#   Dir 4  (Word 1): X (valor objetivo a buscar)
#   Dir 8  (Word 2): Frecuencia resultante (salida escrita con sw)
#   Dir 12 (Word 3): Inicio del arreglo arr[0..N-1]

inicio:
    lw   $s0, 0($zero)          # $s0 = N
    lw   $s1, 4($zero)          # $s1 = X
    addi $s2, $zero, 0          # $s2 = contador de frecuencia = 0
    addi $s3, $zero, 0          # $s3 = indice i = 0
    ori  $s4, $zero, 12         # $s4 = direccion base de arr[0] (byte 12)

loop:
    slt  $t3, $s3, $s0          # $t3 = 1 si i < N, sino 0
    beq  $t3, $zero, guardar    # si i >= N, salir del ciclo

    add  $t0, $s3, $s3          # $t0 = i * 2
    add  $t0, $t0, $t0          # $t0 = i * 4 (desplazamiento en bytes)
    add  $t1, $s4, $t0          # $t1 = direccion efectiva &arr[i]
    lw   $t2, 0($t1)            # $t2 = arr[i]

    beq  $t2, $s1, coincidencia # si arr[i] == X, incrementar contador
    j    siguiente              # si no coincide, saltar incremento

coincidencia:
    addi $s2, $s2, 1            # contador++

siguiente:
    addi $s3, $s3, 1            # i++
    j    loop                   # volver a evaluar condicion del ciclo

guardar:
    sw   $s2, 8($zero)          # guardar resultado en Dir 8 (Word 2)

fin:
    j    fin                    # autosalto final con el resultado almacenado
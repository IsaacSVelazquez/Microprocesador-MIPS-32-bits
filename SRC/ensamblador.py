import sys
import re

# Diccionario de registros (alias y numéricos $0 - $31)
REGISTROS = {
    "$zero": 0, "$0": 0,
    "$at": 1, "$1": 1,
    "$v0": 2, "$2": 2, "$v1": 3, "$3": 3,
    "$a0": 4, "$4": 4, "$a1": 5, "$5": 5, "$a2": 6, "$6": 6, "$a3": 7, "$7": 7,
    "$t0": 8, "$8": 8, "$t1": 9, "$9": 9, "$t2": 10, "$10": 10, "$t3": 11, "$11": 11,
    "$t4": 12, "$12": 12, "$t5": 13, "$13": 13, "$t6": 14, "$14": 14, "$t7": 15, "$15": 15,
    "$s0": 16, "$16": 16, "$s1": 17, "$17": 17, "$s2": 18, "$18": 18, "$s3": 19, "$19": 19,
    "$s4": 20, "$20": 20, "$s5": 21, "$21": 21, "$s6": 22, "$22": 22, "$s7": 23, "$23": 23,
    "$t8": 24, "$24": 24, "$t9": 25, "$25": 25,
    "$k0": 26, "$26": 26, "$k1": 27, "$27": 27,
    "$gp": 28, "$28": 28, "$sp": 29, "$29": 29, "$fp": 30, "$30": 30, "$ra": 31, "$31": 31
}

# Tabla de instrucciones según especificación del curso (hex)
R_FUNCTS = {
    "add": 0x21,
    "sub": 0x23,
    "and": 0x24,
    "or":  0x25,
    "slt": 0x2A
}

I_OPCODES = {
    "addi": 0x09,
    "ori":  0x0D,
    "lw":   0x23,
    "sw":   0x2B,
    "beq":  0x04
}

J_OPCODES = {
    "j": 0x02
}

def parse_reg(token, num_linea):
    token = token.strip().lower()
    if token not in REGISTROS:
        raise ValueError(f"Línea {num_linea}: Registro inválido '{token}'")
    return REGISTROS[token]

def parse_imm(token, num_linea):
    token = token.strip()
    try:
        return int(token, 0) # para soportar decimal y hexadecimal
    except ValueError:
        raise ValueError(f"Línea {num_linea}: Inmediato inválido '{token}'")

def ensamblar(ruta_asm, ruta_hex, ruta_listado):
    with open(ruta_asm, "r", encoding="utf-8") as f:
        lineas_raw = f.readlines()

    etiquetas = {}
    instrucciones = []
    errores = []
    pc = 0

    # PASADA 1:registra las etiquetas y cuenta en PC
    for idx, raw in enumerate(lineas_raw, start=1):
        linea = raw.split("#")[0].strip()
        if not linea:
            continue

        # Detecta las etiquetas (ej. "loop:" o "loop: add $t0, $t1, $t2")
        while ":" in linea:
            etiq, resto = linea.split(":", 1)
            etiq = etiq.strip()
            if not re.match(r"^[A-Za-z_][A-Za-z0-9_]*$", etiq):
                errores.append(f"Línea {idx}: Nombre de etiqueta inválido '{etiq}'")
            elif etiq in etiquetas:
                errores.append(f"Línea {idx}: Etiqueta duplicada '{etiq}'")
            else:
                etiquetas[etiq] = pc
            linea = resto.strip()

        if linea:
            instrucciones.append((idx, pc, linea))
            pc += 4

    # PASADA 2: Codificar instrucciones y validar operandos
    bytes_salida = []
    lineas_listado = ["DIR (HEX)  | PALABRA (HEX) | BINARIO (32 BITS)                | INSTRUCCIÓN",
                      "-" * 85]

    for idx, pc_actual, linea in instrucciones:
        try:
            partes = linea.split(None, 1)
            mnem = partes[0].lower()
            args_str = partes[1] if len(partes) > 1 else ""
            args = [a.strip() for a in args_str.split(",") if a.strip()]

            palabra = 0

            # --- TIPO R ---
            if mnem in R_FUNCTS:
                if len(args) != 3:
                    raise ValueError(f"Línea {idx}: '{mnem}' requiere 3 operandos ($rd, $rs, $rt)")
                rd = parse_reg(args[0], idx)
                rs = parse_reg(args[1], idx)
                rt = parse_reg(args[2], idx)
                funct = R_FUNCTS[mnem]
                palabra = (0 << 26) | (rs << 21) | (rt << 16) | (rd << 11) | (0 << 6) | funct

            # --- TIPO I ---
            elif mnem in I_OPCODES:
                opcode = I_OPCODES[mnem]

                if mnem in ("addi", "ori"):
                    if len(args) != 3:
                        raise ValueError(f"Línea {idx}: '{mnem}' requiere 3 operandos ($rt, $rs, #imm)")
                    rt = parse_reg(args[0], idx)
                    rs = parse_reg(args[1], idx)
                    imm = parse_imm(args[2], idx)

                    if mnem == "addi" and not (-32768 <= imm <= 32767):
                        raise ValueError(f"Línea {idx}: Inmediato fuera de rango con signo (-32768..32767): {imm}")
                    if mnem == "ori" and not (0 <= imm <= 65535):
                        raise ValueError(f"Línea {idx}: Inmediato fuera de rango sin signo (0..65535): {imm}")

                    palabra = (opcode << 26) | (rs << 21) | (rt << 16) | (imm & 0xFFFF)

                elif mnem in ("lw", "sw"):
                    if len(args) != 2:
                        raise ValueError(f"Línea {idx}: '{mnem}' requiere formato $rt, desp($rs)")
                    rt = parse_reg(args[0], idx)
                    m = re.match(r"^([^\(]+)\(([^\)]+)\)$", args[1])
                    if not m:
                        raise ValueError(f"Línea {idx}: Formato de direccionamiento inválido '{args[1]}', use desp($rs)")
                    desp = parse_imm(m.group(1), idx)
                    rs = parse_reg(m.group(2), idx)
                    if not (-32768 <= desp <= 32767):
                        raise ValueError(f"Línea {idx}: Desplazamiento fuera de rango (-32768..32767): {desp}")

                    palabra = (opcode << 26) | (rs << 21) | (rt << 16) | (desp & 0xFFFF)

                elif mnem == "beq":
                    if len(args) != 3:
                        raise ValueError(f"Línea {idx}: 'beq' requiere 3 operandos ($rs, $rt, etiqueta)")
                    rs = parse_reg(args[0], idx)
                    rt = parse_reg(args[1], idx)
                    etiq = args[2]
                    if etiq not in etiquetas:
                        raise ValueError(f"Línea {idx}: Etiqueta indefinida '{etiq}'")
                    destino = etiquetas[etiq]
                    if destino % 4 != 0:
                        raise ValueError(f"Línea {idx}: Destino desalineado en '{etiq}'")
                    offset = (destino - (pc_actual + 4)) // 4
                    if not (-32768 <= offset <= 32767):
                        raise ValueError(f"Línea {idx}: Salto beq fuera de alcance de 16 bits: {offset}")

                    palabra = (opcode << 26) | (rs << 21) | (rt << 16) | (offset & 0xFFFF)

            # --- TIPO J ---
            elif mnem in J_OPCODES:
                if len(args) != 1:
                    raise ValueError(f"Línea {idx}: 'j' requiere 1 etiqueta destino")
                opcode = J_OPCODES[mnem]
                etiq = args[0]
                if etiq not in etiquetas:
                    raise ValueError(f"Línea {idx}: Etiqueta indefinida '{etiq}'")
                destino = etiquetas[etiq]
                if destino % 4 != 0:
                    raise ValueError(f"Línea {idx}: Destino desalineado en '{etiq}'")
                pc_mas_4 = pc_actual + 4
                if (destino & 0xF0000000) != (pc_mas_4 & 0xF0000000):
                    raise ValueError(f"Línea {idx}: Salto 'j' fuera de la región de 256 MiB de PC+4")
                indice = (destino >> 2) & 0x03FFFFFF
                palabra = (opcode << 26) | indice

            else:
                raise ValueError(f"Línea {idx}: Mnemónico desconocido '{mnem}'")

            # Extraer 4 bytes en orden Big-Endian
            b3 = (palabra >> 24) & 0xFF
            b2 = (palabra >> 16) & 0xFF
            b1 = (palabra >> 8) & 0xFF
            b0 = palabra & 0xFF
            bytes_salida.extend([f"{b3:02x}", f"{b2:02x}", f"{b1:02x}", f"{b0:02x}"])

            lineas_listado.append(f"0x{pc_actual:08x} | 0x{palabra:08x}    | {palabra:032b} | {linea}")

        except ValueError as e:
            errores.append(str(e))

    if errores:
        print("ERRORES DE ENSAMBLADO ENCONTRADOS:")
        for err in errores:
            print("  >", err)
        sys.exit(1)

    with open(ruta_hex, "w", encoding="utf-8") as f:
        for b in bytes_salida:
            f.write(b + "\n")

    with open(ruta_listado, "w", encoding="utf-8") as f:
        for l in lineas_listado:
            f.write(l + "\n")

    print(f"Ensamblado exitoso: {len(instrucciones)} instrucciones ({len(bytes_salida)} bytes).")
    print(f"  Imagen cargable : {ruta_hex}")
    print(f"  Listado generado: {ruta_listado}")

if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("Uso: python ensamblador.py <archivo.asm> [salida.txt] [listado.txt]")
        sys.exit(1)
    asm_in = sys.argv[1]
    hex_out = sys.argv[2] if len(sys.argv) > 2 else "programa_algoritmo.txt"
    lst_out = sys.argv[3] if len(sys.argv) > 3 else "listado_algoritmo.txt"
    ensamblar(asm_in, hex_out, lst_out)
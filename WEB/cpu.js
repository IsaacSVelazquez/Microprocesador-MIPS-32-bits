"use strict";

const isa = [
  ["add", "R", 0x21, "Suma dos registros."],
  ["sub", "R", 0x23, "Resta el segundo registro del primero."],
  ["and", "R", 0x24, "AND bit a bit."],
  ["or", "R", 0x25, "OR bit a bit."],
  ["slt", "R", 0x2a, "Escribe 1 si el primer operando es menor con signo."],
  ["addi", "I", 0x09, "Suma un inmediato con extensión de signo."],
  ["ori", "I", 0x0d, "OR con un inmediato extendido con ceros."],
  ["lw", "I", 0x23, "Carga una palabra desde RAM."],
  ["sw", "I", 0x2b, "Guarda una palabra en RAM."],
  ["beq", "I", 0x04, "Salta a PC + 4 + inmediato × 4 si los registros son iguales."],
  ["j", "J", 0x02, "Salta al destino del campo de 26 bits."]
];

const hex = (value, width = 8) => "0x" + value.toString(16).padStart(width, "0").toUpperCase();
const registerNames = "$zero $at $v0 $v1 $a0 $a1 $a2 $a3 $t0 $t1 $t2 $t3 $t4 $t5 $t6 $t7 $s0 $s1 $s2 $s3 $s4 $s5 $s6 $s7 $t8 $t9 $k0 $k1 $gp $sp $fp $ra".split(" ");

function decode(word) {
  const opcode = word >>> 26;
  const funct = word & 63;
  const shamt = (word >>> 6) & 31;
  const entry = isa.find(([, format, code]) =>
    format === "R" ? opcode === 0 && shamt === 0 && funct === code : opcode === code
  );
  return {
    op: entry?.[0], format: entry?.[1], rs: (word >>> 21) & 31,
    rt: (word >>> 16) & 31, rd: (word >>> 11) & 31,
    imm: (word << 16) >> 16, unsignedImm: word & 0xffff, target: (word & 0x3ffffff) * 4
  };
}

function disassemble(word, pc) {
  const {op, format, rs, rt, rd, imm, unsignedImm, target} = decode(word);
  const [a, b, d] = [rs, rt, rd].map(index => registerNames[index]);
  if (!op) return "Instrucción inválida";
  if (format === "R") return `${op} ${d}, ${a}, ${b}`;
  if (op === "j") return `j ${hex((((pc + 4) & 0xf0000000) | target) >>> 0)}`;
  if (op === "beq") return `beq ${a}, ${b}, ${hex((pc + 4 + imm * 4) >>> 0)}`;
  if (op === "lw" || op === "sw") return `${op} ${b}, ${imm}(${a})`;
  return `${op} ${b}, ${a}, ${op === "ori" ? hex(unsignedImm, 4) : imm}`;
}

class CPU {
  constructor(program, data = program.data) {
    this.program = program;
    this.ram = Uint32Array.from(data);
    this.regs = new Uint32Array(32);
    this.pc = this.ir = this.a = this.b = this.alu = this.mdr = this.next = 0;
    this.cycles = this.completed = 0;
    this.stage = "IF";
    this.error = 0;
    this.message = "Listo para buscar la primera instrucción.";
  }

  halt(code, message) {
    this.stage = "STOP";
    this.error = code;
    this.message = `Error ${code} · ${message}`;
  }

  step() {
    if (this.stage === "STOP") return;
    this.cycles++;
    switch (this.stage) {
      case "IF": {
        this.changedRegister = this.changedMemory = undefined;
        const word = this.program.words[this.pc / 4];
        if (word === undefined) return this.halt(1, `PC fuera de ROM o desalineado (${hex(this.pc)}).`);
        this.ir = word;
        this.message = `IF · IR recibe ${hex(word)} desde ${hex(this.pc)}.`;
        this.stage = "ID";
        break;
      }
      case "ID": {
        this.decoded = decode(this.ir);
        const {op, rs, rt} = this.decoded;
        if (!op) return this.halt(2, `Instrucción inválida (${hex(this.ir)}).`);
        this.a = this.regs[rs];
        this.b = this.regs[rt];
        this.message = `ID · ${disassemble(this.ir, this.pc)}. Se capturan los operandos.`;
        this.stage = "EX";
        break;
      }
      case "EX":
        this.execute();
        break;
      case "MEM": {
        const index = this.alu / 4;
        if (!Number.isInteger(index) || index >= this.ram.length) {
          return this.halt(3, `Dirección de datos inválida (${hex(this.alu)}).`);
        }
        if (this.decoded.op === "lw") {
          this.mdr = this.ram[index];
          this.message = `MEM · Lectura de ${hex(this.mdr)} en ${hex(this.alu)}.`;
        } else {
          this.ram[index] = this.b;
          this.changedMemory = index;
          this.message = `MEM · Se guarda ${hex(this.b)} en ${hex(this.alu)}.`;
        }
        this.stage = "WB";
        break;
      }
      case "WB": {
        const {op, format, rd, rt} = this.decoded;
        const destination = format === "R" ? rd : rt;
        this.message = `WB · PC ← ${hex(this.next)}.`;
        if (["add", "sub", "and", "or", "slt", "addi", "ori", "lw"].includes(op) && destination !== 0) {
          this.regs[destination] = op === "lw" ? this.mdr : this.alu;
          this.changedRegister = destination;
          this.message += ` ${registerNames[destination]} ← ${hex(this.regs[destination])}.`;
        }
        this.pc = this.next;
        this.completed++;
        this.stage = "IF";
        break;
      }
    }
  }

  execute() {
    const {op, imm, unsignedImm, target} = this.decoded;
    const a = this.a;
    const b = this.b;
    this.next = (this.pc + 4) >>> 0;
    switch (op) {
      case "add": this.alu = a + b; break;
      case "sub": this.alu = a - b; break;
      case "and": this.alu = a & b; break;
      case "or": this.alu = a | b; break;
      case "slt": this.alu = Number((a | 0) < (b | 0)); break;
      case "ori": this.alu = a | unsignedImm; break;
      case "beq":
        this.alu = a - b;
        if (a === b) this.next = (this.next + imm * 4) >>> 0;
        break;
      case "j":
        this.alu = a + b;
        this.next = ((this.next & 0xf0000000) | target) >>> 0;
        break;
      default: this.alu = a + imm;
    }
    this.alu >>>= 0;
    this.stage = op === "lw" || op === "sw" ? "MEM" : "WB";
    this.message = `EX · ALUOut ← ${hex(this.alu)}. Siguiente PC calculado ${hex(this.next)}.`;
  }
}

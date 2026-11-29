"use strict";

const stages = [
  ["IF", "Búsqueda"], ["ID", "Decodificación"], ["EX", "Ejecución"],
  ["MEM", "Memoria"], ["WB", "Escritura"], ["STOP", "Detención"]
];
const automaticCycleDelayMs = datapathAnimationMs + 400;
const byId = id => document.getElementById(id);
const preset = byId("preset");
const rom = byId("rom");
let loaded = programs[0];
let cpu = new CPU(loaded);
let timer;
let decimal = false;
let rows = [];
let highlighted;
let selectedOperation = "add";
let trace = [];
let lastStage;
const jumpTo = address => 0x08000000 | (address >>> 2);
const exerciseInputs = {
  addi: ["Dato A", "Inmediato con signo", "5", "3"],
  ori: ["Dato A", "Inmediato sin signo", "5", "3"],
  lw: ["Valor inicial en RAM", "Dirección en bytes", "5", "0"],
  sw: ["Dato a almacenar", "Dirección en bytes", "5", "0"],
  j: [null, "Dirección de destino", "", "8"]
};

function exerciseFinished() {
  return loaded.exercise && cpu.completed >= loaded.exercise.instructionCount;
}

for (const {id, name} of programs) preset.add(new Option(name, id));

function drawROM() {
  rows = loaded.words.map((word, index) => {
    const row = document.createElement("tr");
    for (const value of [hex(index * 4), hex(word), disassemble(word, index * 4)]) {
      row.insertCell().textContent = value;
    }
    return row;
  });
  rom.replaceChildren(...rows);
  rom.parentElement.parentElement.scrollTop = 0;
  highlighted = undefined;
}

function renderValues(container, values, label, changed) {
  container.innerHTML = Array.from(values, (value, index) => {
    const formatted = decimal ? (value | 0) : hex(value);
    return `<div${index === changed ? ' class="changed"' : ""}><span>${label(index)}</span><strong>${formatted}</strong></div>`;
  }).join("");
}

function render() {
  const stopped = cpu.stage === "STOP" || exerciseFinished();
  byId("stages").innerHTML = stages.map(([id, name]) =>
    `<div class="stage${cpu.stage === id ? ' active" aria-current="step' : ""}" aria-label="${id} · ${name}"><strong>${id}</strong><span>${name}</span></div>`
  ).join("");
  byId("status").textContent = cpu.message;
  byId("count").textContent = `${cpu.cycles} ciclos · ${cpu.completed} instr.`;
  byId("pc").textContent = `PC ${hex(cpu.pc)}`;
  byId("run").textContent = timer ? "Ⅱ Pausar" : "▶ Ejecutar";
  byId("run").disabled = stopped;
  byId("cycle").disabled = byId("instruction").disabled = Boolean(timer) || stopped;
  const current = rows[cpu.pc / 4];
  if (current !== highlighted) {
    highlighted?.classList.remove("current");
    highlighted?.removeAttribute("aria-current");
    current?.classList.add("current");
    current?.setAttribute("aria-current", "true");
    if (current) {
      const scroller = rom.parentElement.parentElement;
      const top = current.getBoundingClientRect().top - scroller.getBoundingClientRect().top;
      const header = rom.previousElementSibling.offsetHeight;
      if (top < header) scroller.scrollTop += top - header;
      if (top + current.offsetHeight > scroller.clientHeight) {
        scroller.scrollTop += top + current.offsetHeight - scroller.clientHeight;
      }
    }
    highlighted = current;
  }
  byId("signals").innerHTML = [
    ["IR", cpu.ir], ["ALUOut", cpu.alu], ["A", cpu.a], ["B", cpu.b],
    ["MDR", cpu.mdr], ["PC pendiente", cpu.next]
  ].map(([name, value]) => `<div><dt>${name}</dt><dd>${hex(value)}</dd></div>`).join("");
  renderValues(byId("registers"), cpu.regs, index => registerNames[index], cpu.changedRegister);
  renderValues(byId("ram"), cpu.ram, index => hex(index * 4, 2), cpu.changedMemory);
  byId("ram-size").textContent = `${cpu.ram.length} palabras`;
  renderExercise();
  renderDatapath(cpu, lastStage);
}

function renderExercise() {
  const exercise = loaded.exercise;
  const panel = byId("output-panel");
  const tracePanel = byId("trace-panel");
  panel.hidden = tracePanel.hidden = !exercise;
  if (!exercise) return;
  const finished = exerciseFinished();
  panel.dataset.state = cpu.error ? "error" : finished ? "done" : "pending";
  byId("output-title").textContent = `Salida · ${exercise.op.toUpperCase()}`;
  const message = cpu.error ? cpu.message : finished ? exercise.output(cpu) : "Pendiente de ejecución";
  const result = byId("alu-result");
  if (result.textContent !== message) result.textContent = message;
  const list = byId("trace");
  if (list.childElementCount > trace.length) list.replaceChildren();
  const followTrace = list.scrollHeight - list.scrollTop - list.clientHeight < 8;
  for (const message of trace.slice(list.childElementCount)) {
    const item = document.createElement("li");
    item.textContent = message;
    list.append(item);
  }
  if (followTrace) list.scrollTop = list.scrollHeight;
}

function advanceCycle() {
  lastStage = cpu.stage;
  cpu.step();
  if (loaded.exercise) trace.push(cpu.message);
}

function pause() {
  clearInterval(timer);
  timer = undefined;
}

function restart(data) {
  pause();
  cpu = new CPU(loaded, data);
  trace = [];
  lastStage = undefined;
  render();
}

function ramLabel(index) {
  const address = hex(index * 4, 2);
  if (loaded.id !== "frequency") return address;
  const fields = ["Tamaño del arreglo (N)", "Valor buscado (X)", "Resultado inicial"];
  return `${address} · ${fields[index] ?? `Arreglo[${index - 3}]`}`;
}

function drawRAMEditor() {
  const fields = Array.from(cpu.ram, (word, index) => {
    const label = document.createElement("label");
    label.textContent = ramLabel(index);
    const input = document.createElement("input");
    input.type = "text";
    input.spellcheck = false;
    input.autocomplete = "off";
    input.value = String(word | 0);
    input.readOnly = loaded.id === "frequency" && index === 2;
    label.append(input);
    return label;
  });
  byId("ram-fields").replaceChildren(...fields);
  byId("ram-feedback").textContent = "";
}

function parseRAMWord(value) {
  const text = value.trim();
  if (!/^(?:[+-]?\d+|0x[\da-f]{1,8})$/i.test(text)) return null;
  const number = Number(text);
  return number >= -0x80000000 && number <= 0xffffffff ? number >>> 0 : null;
}

byId("ram-form").addEventListener("submit", event => {
  event.preventDefault();
  const inputs = Array.from(byId("ram-fields").querySelectorAll("input"));
  const words = inputs.map(input => parseRAMWord(input.value));
  const feedback = byId("ram-feedback");
  let invalid = words.indexOf(null);
  let message = "Ingresa un entero de 32 bits en decimal o hexadecimal.";
  if (invalid === -1 && loaded.id === "frequency") {
    if (words[0] > words.length - 3) {
      invalid = 0;
      message = `El tamaño del arreglo debe estar entre 0 y ${words.length - 3}.`;
    }
    words[2] = 0;
  }
  for (const [index, input] of inputs.entries()) {
    input.setAttribute("aria-invalid", String(index === invalid));
  }
  if (invalid !== -1) {
    feedback.textContent = `${ramLabel(invalid)} · ${message}`;
    inputs[invalid].focus();
    return;
  }
  restart(words);
  byId("ram-panel").open = true;
  feedback.textContent = "Datos aplicados. Ya puedes ejecutar el programa desde el inicio.";
});

function load(program) {
  loaded = program;
  drawROM();
  restart();
  drawRAMEditor();
}

function loadCustomProgram(program) {
  const existing = programs.findIndex(item => item.id === program.id);
  if (existing === -1) {
    programs.push(program);
    preset.add(new Option(program.name, program.id));
  } else {
    programs[existing] = program;
    preset.options[existing].textContent = program.name;
  }
  preset.value = program.id;
  load(program);
}

function operationProgram(a, b, op) {
  const [, format, code] = isa.find(entry => entry[0] === op);
  const words = [0x8c080000, 0x8c090004];
  const data = [a, b, 0, 0];
  let output = cpu => `$t2 = ${cpu.regs[10] | 0} · ${hex(cpu.regs[10])}`;
  if (format === "R") {
    words.push((8 << 21) | (9 << 16) | (10 << 11) | code);
  } else if (op === "addi" || op === "ori") {
    words.splice(1, 1, ((code << 26) | (8 << 21) | (10 << 16) | (b & 0xffff)) >>> 0);
  } else if (op === "lw" || op === "sw") {
    words.splice(1);
    if (op === "lw") {
      words[0] = ((code << 26) | (10 << 16) | b) >>> 0;
      data.fill(0);
      data[b / 4] = a;
    } else {
      words.push(((code << 26) | (8 << 16) | b) >>> 0);
      output = cpu => `RAM[${hex(cpu.alu, 2)}] = ${cpu.ram[cpu.alu / 4] | 0} · ${hex(cpu.ram[cpu.alu / 4])}`;
    }
  } else if (op === "beq") {
    words.push((code << 26) | (8 << 21) | (9 << 16) | 1);
    output = cpu => `${cpu.pc === 16 ? "Rama tomada" : "Rama no tomada"} · PC = ${hex(cpu.pc)}`;
  } else {
    words.splice(0, words.length, jumpTo(b));
    output = cpu => `PC = ${hex(cpu.pc)}`;
  }
  const instructionCount = words.length;
  const requiredWords = op === "beq" ? 5 : op === "j" ? b / 4 + 1 : words.length;
  while (words.length < requiredWords) words.push(jumpTo(words.length * 4));
  return {
    id: "alu", name: `Ejercicio · ${op.toUpperCase()}`, words, data,
    exercise: {op, instructionCount, output}
  };
}

function chooseOperation(op) {
  selectedOperation = op;
  const [labelA, labelB, a, b] = exerciseInputs[op] ?? ["Dato A", "Dato B", "5", "3"];
  byId("label-a").textContent = labelA ?? "";
  byId("label-b").textContent = labelB;
  const inputs = [byId("operand-a"), byId("operand-b")];
  inputs[0].closest("label").hidden = labelA === null;
  inputs[0].disabled = labelA === null;
  [a, b].forEach((value, index) => {
    inputs[index].value = value;
    inputs[index].removeAttribute("aria-invalid");
  });
  const description = isa.find(entry => entry[0] === op)[3];
  byId("alu-help").textContent = `${description} Usa decimal o hexadecimal con prefijo 0x.`;
  byId("alu-error").textContent = "";
  for (const button of byId("operation-groups").querySelectorAll("button")) {
    button.setAttribute("aria-pressed", String(button.dataset.op === op));
  }
}

for (const [format, title] of [["R", "Formato R · Registros"], ["I", "Formato I · Inmediato y memoria"], ["J", "Formato J · Salto"]]) {
  const group = document.createElement("details");
  group.open = true;
  const summary = document.createElement("summary");
  summary.textContent = title;
  const actions = document.createElement("div");
  for (const [op] of isa.filter(entry => entry[1] === format)) {
    const button = document.createElement("button");
    button.type = "button";
    button.dataset.op = op;
    button.textContent = op.toUpperCase();
    button.addEventListener("click", () => chooseOperation(op));
    actions.append(button);
  }
  group.append(summary, actions);
  byId("operation-groups").append(group);
}
chooseOperation(selectedOperation);

byId("alu-form").addEventListener("submit", event => {
  event.preventDefault();
  const inputs = [byId("operand-a"), byId("operand-b")];
  const values = inputs.map(input => input.disabled ? 0 : parseRAMWord(input.value));
  let invalid = values.indexOf(null);
  let hint = "Ingresa un entero de 32 bits en decimal o hexadecimal.";
  const b = values[1];
  if (invalid === -1) {
    const op = selectedOperation;
    if ((op === "lw" || op === "sw") && ![0, 4, 8, 12].includes(b)) {
      invalid = 1;
      hint = "Elige una dirección de RAM alineada (0, 4, 8 o 12).";
    }
    if (op === "j" && ![4, 8, 12].includes(b)) {
      invalid = 1;
      hint = "Elige un destino de ROM para este ejercicio (4, 8 o 12).";
    }
    if ((op === "addi" && (b | 0) !== ((b << 16) >> 16)) || (op === "ori" && b > 0xffff)) {
      invalid = 1;
      hint = op === "addi" ? "Usa un inmediato entre −32768 y 32767." : "Usa un inmediato entre 0 y 65535.";
    }
  }
  const error = byId("alu-error");
  inputs.forEach((input, index) => input.setAttribute("aria-invalid", String(index === invalid)));
  if (invalid !== -1) {
    error.textContent = hint;
    inputs[invalid].focus();
    return;
  }
  error.textContent = "";
  loadCustomProgram(operationProgram(...values, selectedOperation));
  byId("run").click();
});

preset.addEventListener("change", () => {
  const program = programs.find(item => item.id === preset.value);
  byId("input-error").textContent = "";
  load(program);
});

byId("cycle").addEventListener("click", () => {
  advanceCycle();
  render();
});

byId("instruction").addEventListener("click", () => {
  const completed = cpu.completed;
  do {
    advanceCycle();
  } while (cpu.completed === completed && cpu.stage !== "STOP");
  render();
});

byId("run").addEventListener("click", () => {
  if (timer) {
    pause();
  } else {
    timer = setInterval(() => {
      const previousPC = cpu.pc;
      advanceCycle();
      if (cpu.stage === "STOP" || exerciseFinished()) pause();
      if (cpu.stage === "IF" && cpu.pc === previousPC) {
        pause();
        cpu.message += " Salto a la misma dirección. Ejecución pausada.";
      }
      render();
    }, automaticCycleDelayMs);
  }
  render();
});

byId("reset").addEventListener("click", () => restart(cpu.ram));
byId("format").addEventListener("click", event => {
  decimal = !decimal;
  event.currentTarget.setAttribute("aria-pressed", String(decimal));
  render();
});

byId("load").addEventListener("click", () => {
  const lines = byId("program").value.split(/\r?\n/).map(line => line.trim()).filter(Boolean);
  const error = byId("input-error");
  if (lines.length === 0 || lines.length > 1024) {
    error.textContent = "Ingresa entre 1 y 1024 palabras.";
    return;
  }
  const invalid = lines.findIndex(line => !/^(0x)?[\da-f]{8}$/i.test(line));
  if (invalid !== -1) {
    error.textContent = `La palabra ${invalid + 1} debe tener exactamente ocho dígitos hexadecimales.`;
    return;
  }
  error.textContent = "";
  const program = {
    id: "custom", name: "Programa personalizado",
    words: lines.map(line => Number.parseInt(line, 16)), data: [0, 0, 0, 0]
  };
  loadCustomProgram(program);
});

function drawISA(filter) {
  byId("isa").innerHTML = isa.filter(([, format]) => filter === "Todos" || format === filter)
    .map(([op, format, code, info]) =>
      `<tr><td>${op}</td><td>${format}</td><td>${format === "R" ? "funct" : "opcode"} ${hex(code, 2)}</td><td>${info}</td></tr>`
    ).join("");
}

const filters = document.querySelectorAll("[data-filter]");
for (const button of filters) {
  button.addEventListener("click", () => {
    for (const option of filters) option.setAttribute("aria-pressed", String(option === button));
    drawISA(button.dataset.filter);
  });
}

drawISA("Todos");
load(loaded);

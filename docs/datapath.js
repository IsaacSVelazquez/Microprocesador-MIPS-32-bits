"use strict";

const datapathNodes = {
  pc: [20, 155, 66, "PC", "dirección"],
  rom: [112, 155, 106, "ROM", "instrucciones"],
  ir: [244, 155, 82, "IR", "y PC capturado"],
  regs: [352, 155, 108, "Registros", "lectura / escritura"],
  operands: [486, 155, 86, "A / B", "operandos"],
  mux: [607, 155, 64, "MUX", "ALUSrc", "mux"],
  alu: [706, 150, 75, "ALU", "", "alu"],
  aluout: [807, 155, 87, "ALUOut", "resultado"],
  ram: [920, 155, 84, "RAM", "datos"],
  mdr: [1030, 155, 60, "MDR", "lectura"],
  next: [706, 40, 128, "MUX de PC", "secuencial / destino", "mux"],
  plus4: [647, 102, 47, "+4", "", "sum"],
  branch: [908, 40, 105, "Rama / salto", "destino"],
  pending: [503, 40, 126, "PendingPC", "próxima dirección"],
  control: [352, 40, 108, "Control", "ID / secuenciador", "ellipse"],
  imm: [486, 262, 118, "Extensión", "signo / ceros", "ellipse"],
  wbmux: [706, 333, 126, "MUX de escritura", "ALUOut / MDR", "mux"]
};

const datapathEdges = {
  fetch: ["M86 182H112", "pc", "rom"],
  word: ["M218 182H244", "rom", "ir"],
  registerFields: ["M326 182H352", "ir", "regs"],
  opcode: ["M285 155V67H352", "ir", "control", true],
  latch: ["M460 182H486", "regs", "operands"],
  immediate: ["M285 209V289H486", "ir", "imm"],
  immMux: ["M604 289H638V204", "imm", "mux"],
  operandMux: ["M572 182H607", "operands", "mux"],
  aBypass: ["M529 155V101H736V161", "operands", "alu"],
  aluInput: ["M671 182H689V197H706", "mux", "alu"],
  aluControl: ["M406 94V222H750V200", "control", "alu", true],
  result: ["M781 182H807", "alu", "aluout"],
  address: ["M894 182H920", "aluout", "ram"],
  store: ["M529 209V236H947V209", "operands", "ram"],
  read: ["M1004 182H1030", "ram", "mdr"],
  fromMdr: ["M1060 209V360H832", "mdr", "wbmux"],
  fromAlu: ["M850 209V312H769V337", "aluout", "wbmux"],
  write: ["M706 360H406V209", "wbmux", "regs"],
  pcBase: ["M298 155V114H647", "ir", "plus4", true],
  sequential: ["M694 131H719V41", "plus4", "next", true],
  branchBase: ["M694 131H952V94", "plus4", "branch", true],
  targetField: ["M310 155V25H964V40", "ir", "branch", true],
  targetPC: ["M908 67H834", "branch", "next", true],
  zero: ["M756 168V90", "alu", "next", true],
  nextPC: ["M706 67H629", "next", "pending", true],
  commitPC: ["M565 40V12H53V155", "pending", "pc", true]
};

function moduleShape(width, shape) {
  switch (shape) {
    case "alu": return '<path d="M0 0L75 24V40L0 64V40L13 32L0 24Z"/>';
    case "sum": return '<path d="M0 0L47 17V37L0 54V36L10 27L0 18Z"/>';
    case "mux": return `<path d="M0 0L${width} 8V46L0 54Z"/>`;
    case "ellipse": return `<ellipse cx="${width / 2}" cy="27" rx="${width / 2}" ry="27"/>`;
    default: return `<rect width="${width}" height="54" rx="3"/>`;
  }
}

const diagram = document.getElementById("datapath-graph");
diagram.innerHTML = `
  <title id="graph-title">Ruta de datos del procesador MIPS32</title>
  <desc id="graph-desc">El PC dirige la búsqueda en ROM. IR alimenta control y registros. A y B pasan por la ALU y ALUOut hacia RAM o el multiplexor de escritura. PendingPC devuelve la próxima dirección al PC.</desc>
  <defs>
    ${[["idle", "#60758f"], ["flow", "#a9bcff"], ["control", "#78dcb3"]].map(([id, color]) =>
    `<marker id="route-${id}" viewBox="0 0 8 8" refX="7" refY="4" markerWidth="6" markerHeight="6" orient="auto"><path d="M0 0L8 4L0 8Z" fill="${color}"/></marker>`).join("")}
  </defs>
  ${Object.entries(datapathEdges).map(([id, [path, , , control]]) =>
    `<path class="dp-edge${control ? " dp-control" : ""}" data-edge="${id}" d="${path}"/>`).join("")}
  ${Object.entries(datapathNodes).map(([id, [x, y, w, title, subtitle, shape]]) =>
    `<g class="dp-node" data-node="${id}" transform="translate(${x} ${y})">${moduleShape(w, shape)}<text x="${w / 2}" y="${subtitle ? 23 : shape === "alu" ? 36 : 31}">${title}</text>${subtitle ? `<text class="dp-subtitle" x="${w / 2}" y="40">${subtitle}</text>` : ""}</g>`).join("")}
  <g id="datapath-pulses" aria-hidden="true"></g>
`;
const edgeElements = diagram.querySelectorAll("[data-edge]");
const nodeElements = diagram.querySelectorAll("[data-node]");
const datapathCaption = document.getElementById("datapath-caption");
const pulseLayer = diagram.querySelector("#datapath-pulses");
const svgNamespace = "http://www.w3.org/2000/svg";
const datapathAnimationMs = 2400;
let animationFrame;
let animatedCPU;
let animatedCycle;

function activeDatapathEdges(stage, op, error, writing, branchTaken) {
  switch (stage) {
    case "IF": return error ? ["fetch"] : ["fetch", "word"];
    case "ID": return error ? ["opcode"] : ["opcode", "registerFields", "latch"];
    case "EX": {
      const edges = ["aBypass", "aluInput", "aluControl", "result", "pcBase", "nextPC"];
      if (["addi", "ori", "lw", "sw"].includes(op)) edges.push("immediate", "immMux");
      else edges.push("operandMux");
      if (op === "beq") edges.push("zero", "branchBase", "targetField");
      if (op === "j") edges.push("branchBase", "targetField", "targetPC");
      else edges.push(branchTaken ? "targetPC" : "sequential");
      return edges;
    }
    case "MEM":
      if (error) return ["address"];
      return ["address", op === "lw" ? "read" : "store"];
    case "WB":
      return writing ? ["commitPC", op === "lw" ? "fromMdr" : "fromAlu", "write"] : ["commitPC"];
    default: return [];
  }
}

function animateDatapath(edges) {
  cancelAnimationFrame(animationFrame);
  pulseLayer.replaceChildren();
  if (!edges.length || matchMedia("(prefers-reduced-motion: reduce)").matches) return;
  const arrivals = new Map();
  // Route dependencies follow the modules, with parallel inputs converging at the same block.
  function startAt(id, visiting = new Set()) {
    const source = datapathEdges[id][1];
    if (visiting.has(source)) return 0;
    if (arrivals.has(id)) return arrivals.get(id);
    const upstream = edges.filter(edge => datapathEdges[edge][2] === source);
    const parents = new Set([...visiting, source]);
    const start = upstream.length ? Math.max(...upstream.map(edge => startAt(edge, parents) + 1)) : 0;
    arrivals.set(id, start);
    return start;
  }
  const paths = edges.map(id => {
    const path = diagram.querySelector(`[data-edge="${id}"]`);
    const dot = document.createElementNS(svgNamespace, "circle");
    dot.setAttribute("r", "4.6");
    dot.setAttribute("class", datapathEdges[id][3] ? "dp-pulse dp-pulse-control" : "dp-pulse");
    dot.setAttribute("visibility", "hidden");
    pulseLayer.append(dot);
    return {path, dot, length: path.getTotalLength(), start: startAt(id)};
  });
  const legTime = datapathAnimationMs / (Math.max(...paths.map(path => path.start)) + 1);
  let started;
  function frame(now) {
    started ??= now;
    const elapsed = now - started;
    for (const {path, dot, length, start} of paths) {
      const fraction = elapsed / legTime - start;
      const visible = fraction >= 0 && fraction <= 1;
      dot.setAttribute("visibility", visible ? "visible" : "hidden");
      if (visible) {
        const point = path.getPointAtLength(length * fraction);
        dot.setAttribute("cx", point.x);
        dot.setAttribute("cy", point.y);
      }
    }
    if (elapsed < datapathAnimationMs) animationFrame = requestAnimationFrame(frame);
    else pulseLayer.replaceChildren();
  }
  animationFrame = requestAnimationFrame(frame);
}

function renderDatapath(cpu, lastStage) {
  const {op} = decode(cpu.ir);
  const branchTaken = op === "beq" && cpu.a === cpu.b;
  const edges = activeDatapathEdges(lastStage, op, cpu.error, cpu.changedRegister !== undefined, branchTaken);
  const nodes = new Set(edges.flatMap(id => datapathEdges[id].slice(1, 3)));
  for (const edge of edgeElements) edge.classList.toggle("active", edges.includes(edge.dataset.edge));
  for (const node of nodeElements) node.classList.toggle("active", nodes.has(node.dataset.node));
  if (animatedCPU !== cpu || animatedCycle !== cpu.cycles) {
    animatedCPU = cpu;
    animatedCycle = cpu.cycles;
    animateDatapath(edges);
  }
  const stage = lastStage ? `Último ciclo: ${lastStage}` : "Avanza un ciclo o ejecuta el programa";
  const instruction = lastStage && op && !cpu.error ? ` · ${op.toUpperCase()}` : "";
  datapathCaption.textContent = `${stage}${instruction} · Siguiente estado: ${cpu.stage}`;
}

// Tool registry (NFR-51): every file in the tools folder is a tool. To add a tool, add ONE new file there.
// Files starting with "_" are helpers, not tools.
const fs = require('fs');
const path = require('path');

const DEFAULTS = {
  requires: [],     // tools that must have run first
  required: false,  // the orchestrator guarantees this tool runs even if the AI skips it
  exposed: true,    // visible to the AI (false = only our code calls it)
  final: false,     // runs last, after the summary is written
  parameters: { type: 'object', properties: {} },
  summarize: () => 'done',
};

function validate(t, file) {
  if (!t || typeof t.name !== 'string' || !/^[a-z][a-z0-9_]*$/.test(t.name)) throw new Error(`Tool ${file}: invalid name`);
  if (typeof t.description !== 'string' || !t.description.trim()) throw new Error(`Tool ${t.name}: description required`);
  if (typeof t.run !== 'function') throw new Error(`Tool ${t.name}: run() required`);
}

function createRegistry(dir) {
  const tools = new Map();
  for (const file of fs.readdirSync(dir).sort()) {
    if (!file.endsWith('.js') || file.startsWith('_')) continue;
    const mod = require(path.resolve(dir, file));
    validate(mod, file);
    if (tools.has(mod.name)) throw new Error(`Duplicate tool name: ${mod.name}`);
    tools.set(mod.name, { ...DEFAULTS, ...mod });
  }
  for (const t of tools.values()) {
    for (const r of t.requires) if (!tools.has(r)) throw new Error(`Tool ${t.name} requires unknown tool ${r}`);
  }
  const order = [];
  const mark = new Map();
  const visit = (name) => {
    if (mark.get(name) === 'done') return;
    if (mark.get(name) === 'visiting') throw new Error(`Circular tool dependency at ${name}`);
    mark.set(name, 'visiting');
    tools.get(name).requires.forEach(visit);
    mark.set(name, 'done');
    order.push(name);
  };
  [...tools.keys()].forEach(visit);

  return {
    get: (n) => tools.get(n),
    has: (n) => tools.has(n),
    all: () => [...tools.values()],
    order: () => [...order],
    exposedSpecs: () => [...tools.values()].filter((t) => t.exposed)
      .map(({ name, description, parameters }) => ({ name, description, parameters })),
  };
}

module.exports = { createRegistry };

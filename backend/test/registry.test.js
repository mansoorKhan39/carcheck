const test = require('node:test');
const assert = require('node:assert');
const fs = require('fs');
const os = require('os');
const path = require('path');
const { createRegistry } = require('../src/agent/registry');
const { runAgent } = require('../src/agent/orchestrator');
const { makeCtx } = require('../testlib/fakes');

const TOOLS = path.join(__dirname, '..', 'src', 'agent', 'tools');

test('real tools load and dependency order is respected', () => {
  const r = createRegistry(TOOLS);
  const o = r.order();
  assert.ok(o.length >= 8);
  assert.ok(o.indexOf('predict_fair_price') < o.indexOf('detect_anomalies'));
  assert.ok(o.indexOf('detect_anomalies') < o.indexOf('compute_negotiation_target'));
  assert.ok(o.indexOf('compute_negotiation_target') < o.indexOf('draft_seller_message'));
});

test('the AI only sees tools marked exposed (not save_report or parse_listing)', () => {
  const names = createRegistry(TOOLS).exposedSpecs().map((s) => s.name);
  assert.ok(names.includes('predict_fair_price'));
  assert.ok(!names.includes('save_report'));
  assert.ok(!names.includes('parse_listing'));
});

function tmpToolDir(files) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'tools-'));
  for (const [name, body] of Object.entries(files)) fs.writeFileSync(path.join(dir, name), body);
  return dir;
}

test('registry rejects bad tools: unknown dependency, cycle, duplicate name, missing run()', () => {
  const mk = (name, req) => `module.exports={name:'${name}',description:'d',requires:${JSON.stringify(req)},run:async()=>({})}`;
  assert.throws(() => createRegistry(tmpToolDir({ 'a.js': mk('a', ['zzz']) })), /unknown tool/);
  assert.throws(() => createRegistry(tmpToolDir({ 'a.js': mk('a', ['b']), 'b.js': mk('b', ['a']) })), /Circular/);
  assert.throws(() => createRegistry(tmpToolDir({ 'a.js': mk('a', []), 'b.js': mk('a', []) })), /Duplicate/);
  assert.throws(() => createRegistry(tmpToolDir({ 'a.js': "module.exports={name:'a',description:'d'}" })), /run\(\)/);
});

// NFR-51: a new tool is added by creating ONE new file; no existing file is edited.
test('NFR-51: dropping one new file into tools/ adds a tool that the agent runs', async () => {
  const file = path.join(TOOLS, 'zz_temp_test_tool.js');
  fs.writeFileSync(file, `module.exports={name:'zz_temp_test_tool',description:'test tool',required:true,
    async run(ctx){ctx.state.extra='ran';return {ok:true};},summarize:()=> 'temp tool ran'};`);
  try {
    const before = createRegistry(TOOLS).all().length;
    const registry = createRegistry(TOOLS);
    assert.ok(registry.has('zz_temp_test_tool'));
    assert.strictEqual(registry.all().length, before);
    const ctx = makeCtx();
    const { state } = await runAgent({ llm: null, registry, ctx, system: 's', task: 't' });
    assert.strictEqual(state.extra, 'ran');
    assert.ok(ctx.traces.some((t) => t.tool === 'zz_temp_test_tool'));
  } finally {
    fs.unlinkSync(file);
  }
  assert.ok(!createRegistry(TOOLS).has('zz_temp_test_tool'));
});

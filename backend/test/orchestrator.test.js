const test = require('node:test');
const assert = require('node:assert');
const path = require('path');
const { createRegistry } = require('../src/agent/registry');
const { runAgent } = require('../src/agent/orchestrator');
const { makeCtx, scriptedLLM, call, prediction } = require('../testlib/fakes');

const registry = createRegistry(path.join(__dirname, '..', 'src', 'agent', 'tools'));
const run = (ctx) => runAgent({ llm: ctx.llm, registry, ctx, system: 'sys', task: 'task' });

const GOOD_DRAFTS = JSON.stringify({
  en: 'Assalam o Alaikum, I am interested. 1. Has it had an accident? I can offer around PKR 3,200,000 if all is fine.',
  romanUrdu: 'Assalam o Alaikum, mujhe dilchaspi hai. 1. Kya accident hua? Main taqreeban PKR 3,200,000 de sakta hoon.',
});

test('AI picks tools in order, writes drafts and summary: everything passes the checks', async () => {
  const llm = scriptedLLM([
    { toolCalls: [call('predict_fair_price')] },
    { toolCalls: [call('detect_anomalies'), call('find_comparables')] },
    { toolCalls: [call('compute_negotiation_target')] },
    { toolCalls: [call('generate_inspection_checklist'), call('draft_seller_message')] },
    { text: GOOD_DRAFTS },                                    // consumed by draft_seller_message
    { text: 'Verdict is fair. The range is PKR 3,000,000 to PKR 3,400,000. Please get a mechanic to check the car.' },
  ]);
  const ctx = makeCtx({ llm });
  const { state } = await run(ctx);
  assert.strictEqual(state.verdict, 'FAIR');
  assert.strictEqual(state.draftSource, 'ai');
  assert.strictEqual(state.summarySource, 'llm');
  assert.match(state.summary, /^Verdict: Fair\./);
  assert.strictEqual(ctx.saved.length, 1);
  assert.ok(!ctx.traces.some((t) => /run by orchestrator/.test(t.summary)), 'AI did everything itself');
  assert.deepStrictEqual(ctx.traces.map((t) => t.tool).slice(0, 2), ['predict_fair_price', 'detect_anomalies']);
  assert.strictEqual(ctx.traces[ctx.traces.length - 1].tool, 'save_report'); // saving is always last
});

test('a tool called too early is refused with an error the AI can read', async () => {
  const llm = scriptedLLM([{ toolCalls: [call('detect_anomalies')] }, { text: 'ok' }]);
  const ctx = makeCtx({ llm });
  await run(ctx);
  const toolMsg = llm.calls[1].messages.find((m) => m.role === 'tool');
  assert.match(toolMsg.content, /Call these tools first: predict_fair_price/);
  assert.ok(ctx.saved.length === 1, 'the report is still completed by the orchestrator');
});

test('a lazy AI that calls nothing still gets a COMPLETE report (required tools run by us)', async () => {
  const llm = scriptedLLM([{ text: 'Looks fine.' }, { text: 'not json at all' }]);
  const ctx = makeCtx({ llm });
  const { state } = await run(ctx);
  for (const k of ['prediction', 'flags', 'verdict', 'comparables', 'negotiation', 'checklist', 'sellerQuestions', 'drafts', 'summary']) {
    assert.ok(state[k] !== undefined, `missing ${k}`);
  }
  assert.strictEqual(state.draftSource, 'template'); // bad AI JSON => template
  assert.ok(ctx.traces.some((t) => /run by orchestrator/.test(t.summary)));
});

test('unknown tool names from the AI get UNKNOWN_TOOL, not a crash', async () => {
  const llm = scriptedLLM([{ toolCalls: [call('delete_everything')] }, { text: 'done' }]);
  const ctx = makeCtx({ llm });
  await run(ctx);
  assert.match(llm.calls[1].messages.find((m) => m.role === 'tool').content, /UNKNOWN_TOOL/);
});

test('the hidden save_report tool cannot be called by the AI', async () => {
  const llm = scriptedLLM([{ toolCalls: [call('save_report')] }, { text: 'done' }]);
  const ctx = makeCtx({ llm });
  await run(ctx);
  assert.match(llm.calls[1].messages.find((m) => m.role === 'tool').content, /UNKNOWN_TOOL/);
  assert.strictEqual(ctx.saved.length, 1); // still saved exactly once, by the orchestrator, after the summary
  assert.ok(ctx.saved[0].summary);
});

test('same tool called twice runs only once', async () => {
  const llm = scriptedLLM([{ toolCalls: [call('predict_fair_price'), call('predict_fair_price')] }, { text: 'x' }]);
  const ctx = makeCtx({ llm });
  await run(ctx);
  assert.strictEqual(ctx.traces.filter((t) => t.tool === 'predict_fair_price').length, 1);
});

test('no AI configured: same tools run in deterministic mode', async () => {
  const ctx = makeCtx({ llm: null });
  const { state } = await run(ctx);
  assert.strictEqual(state.draftSource, 'template');
  assert.strictEqual(state.summarySource, 'template');
  assert.ok(ctx.traces.some((t) => /no AI configured/.test(t.summary)));
  assert.strictEqual(ctx.saved.length, 1);
});

test('AI provider down: the error reaches the caller and nothing is saved (NFR-30)', async () => {
  const err = Object.assign(new Error('AI_UNAVAILABLE'), { code: 'AI_UNAVAILABLE', status: 503 });
  const ctx = makeCtx({ llm: scriptedLLM([err]) });
  await assert.rejects(run(ctx), (e) => e.code === 'AI_UNAVAILABLE');
  assert.strictEqual(ctx.saved.length, 0);
});

test('an AI that stops after the step limit still yields a report', async () => {
  const llm = scriptedLLM(Array(20).fill({ toolCalls: [call('find_comparables')] }));
  const ctx = makeCtx({ llm });
  const { state } = await runAgent({ llm, registry, ctx, system: 's', task: 't', maxSteps: 3 });
  assert.ok(state.summary);
  assert.strictEqual(ctx.saved.length, 1);
  assert.strictEqual(llm.calls.length >= 3, true);
});

// ---- honesty of the summary ----
const summaryFor = async (text, extra = {}) => {
  const ctx = makeCtx({ llm: scriptedLLM([{ text }, { text: 'bad' }]), ...extra });
  return (await run(ctx)).state;
};

test('summary: a "safe" claim is removed, the rest is kept', async () => {
  const s = await summaryFor('This car is safe to buy. The price looks fair for the market.');
  assert.doesNotMatch(s.summary, /safe to buy/);
  assert.match(s.summary, /price looks fair/);
});

test('summary: contradicting the verdict falls back to the template', async () => {
  const s = await summaryFor('This is overpriced, do not buy.');
  assert.strictEqual(s.summarySource, 'template');
  assert.doesNotMatch(s.summary, /overpriced/i);
});

test('summary: an invented price falls back to the template', async () => {
  const s = await summaryFor('The car is worth PKR 9,999,999 in this market.');
  assert.strictEqual(s.summarySource, 'template');
  assert.doesNotMatch(s.summary, /9,999,999/);
});

test('summary: LOW confidence always says "unsure"; mechanic advice is always present', async () => {
  const s = await summaryFor('Fine.', { pred: prediction({ confidence: 'LOW', comparable_count: 3 }) });
  assert.match(s.summary, /I am unsure/);
  assert.match(s.summary, /mechanic|inspection/i);
});

// ---- SUSPICIOUS: no price advice ----
test('SUSPICIOUS listing: verdict, no negotiation target, no offer in the drafts', async () => {
  const ctx = makeCtx({
    llm: null, fields: { price: 1600000 },
    anomaly: { is_anomaly: true, anomaly_score: -0.2, price_ratio: -0.5, km_per_year: 7500,
      reasons: [{ code: 'PRICE_FAR_BELOW_RANGE', severity: 'HIGH', evidence: 'Price is 50% below the estimate.' }] },
  });
  const { state } = await run(ctx);
  assert.strictEqual(state.verdict, 'SUSPICIOUS');
  assert.strictEqual(state.negotiation.target, null);
  assert.doesNotMatch(state.drafts.en, /offer/);
  assert.ok(state.sellerQuestions.some((q) => /much lower/.test(q)));
  assert.match(state.summary, /SUSPICIOUS|verify/i);
});

// ---- checklist ----
test('checklist: general items always; model-specific items only when the knowledge base has them', async () => {
  const without = (await run(makeCtx({ llm: null }))).state;
  assert.ok(without.checklist.length >= 20);
  assert.ok(!without.checklist.some((c) => c.group === 'Model-specific'));
  const withKb = (await run(makeCtx({ llm: null, kb: { commonFaults: ['fault one'], checklistItems: ['check two'] } }))).state;
  const specific = withKb.checklist.filter((c) => c.group === 'Model-specific').map((c) => c.item);
  assert.deepStrictEqual(specific, ['Known weak point to check: fault one', 'check two']);
});

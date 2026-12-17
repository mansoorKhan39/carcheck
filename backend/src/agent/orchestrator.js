const { finalizeSummary } = require('./guard');

// The AI chooses which tool to call and in what order. The orchestrator adds guardrails:
//  - a tool whose prerequisites have not run is refused (the AI gets an error and tries again)
//  - every `required` tool is run by us if the AI skipped it, so a weak AI can never produce a half report
//  - the final summary passes the honesty checks, then the `final` tools (save) run
// With llm = null no AI is used and the same required tools run in order (deterministic mode).
async function runAgent({ llm, registry, ctx, system, task, maxSteps = 10 }) {
  ctx.state = ctx.state || {};
  ctx.state.fields = ctx.fields;
  const done = new Map();
  const note = (by) => (by ? ` (${by})` : '');

  async function exec(name, args, by) {
    const tool = registry.get(name);
    if (done.has(name)) return { ...done.get(name), note: 'already done' };
    const missing = tool.requires.filter((r) => !done.has(r));
    if (missing.length) return { error: `Call these tools first: ${missing.join(', ')}` };
    const result = await ctx.trace(name, () => tool.run(ctx, args || {}), (r) => tool.summarize(r) + note(by));
    done.set(name, result);
    if (ctx.onStep) await ctx.onStep(name);
    return result;
  }

  async function ensure(name, by) {
    const tool = registry.get(name);
    for (const r of tool.requires) await ensure(r, by);
    if (!done.has(name)) await exec(name, {}, by);
  }

  let finalText = '';
  if (llm) {
    const messages = [{ role: 'user', text: task }];
    const specs = registry.exposedSpecs();
    for (let step = 0; step < maxSteps; step++) {
      const res = await llm.chat({ system, messages, tools: specs });
      messages.push({ role: 'assistant', text: res.text, toolCalls: res.toolCalls, raw: res.raw });
      if (!res.toolCalls.length) { finalText = res.text || ''; break; }
      for (const call of res.toolCalls) {
        const known = registry.has(call.name) && registry.get(call.name).exposed;
        const result = known ? await exec(call.name, call.args) : { error: 'UNKNOWN_TOOL' };
        messages.push({ role: 'tool', toolCallId: call.id, name: call.name, content: JSON.stringify(result) });
      }
    }
  }

  for (const name of registry.order()) {
    const t = registry.get(name);
    if (t.required && !t.final) await ensure(name, llm ? 'run by orchestrator' : 'no AI configured');
  }

  const summary = await ctx.trace('write_summary',
    async () => finalizeSummary({ text: finalText, state: ctx.state }),
    (r) => (r.source === 'llm' ? 'Summary written by the AI and passed the honesty checks' : 'Summary built from a template'));
  ctx.state.summary = summary.text;
  ctx.state.summarySource = summary.source;

  for (const name of registry.order()) {
    const t = registry.get(name);
    if (t.required && t.final) await ensure(name);
  }
  return { state: ctx.state, toolsRun: [...done.keys()] };
}

module.exports = { runAgent };

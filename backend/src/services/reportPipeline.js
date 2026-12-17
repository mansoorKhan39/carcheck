const Report = require('../models/Report');
const ml = require('./ml');
const knowledge = require('./knowledge');
const store = require('./reportStore');
const { traced } = require('./trace');
const { findComparables } = require('./comparables');
const { getLLM } = require('../llm');
const { registry } = require('../agent');
const { runAgent } = require('../agent/orchestrator');
const { AGENT_SYSTEM_PROMPT, buildTask } = require('../agent/prompt');

const PROGRESS = {
  predict_fair_price: 20, detect_anomalies: 40, find_comparables: 55,
  compute_negotiation_target: 65, generate_inspection_checklist: 75, draft_seller_message: 90,
};

// Runs the agent for one report. No LLM_PROVIDER set => deterministic mode (same tools, no AI).
// AI provider down => error AI_UNAVAILABLE (NFR-30); the controller refunds the quota.
async function runPipeline(report) {
  const llm = getLLM();
  const fields = report.toObject().fields;
  const ctx = {
    fields, state: {}, llm,
    services: {
      ml, findComparables, knowledge,
      saveReport: (state) => store.save(report, state, { agent: !!llm, provider: llm ? llm.name : null }),
    },
    trace: (tool, fn, summarize) => traced(report._id, tool, fn, summarize),
    onStep: (name) => Report.updateOne({ _id: report._id }, { progress: PROGRESS[name] || 0 }),
  };
  await runAgent({ llm, registry, ctx, system: AGENT_SYSTEM_PROMPT, task: buildTask(fields) });
  return report;
}

module.exports = { runPipeline };

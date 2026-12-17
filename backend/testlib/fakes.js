// Fakes so the agent can be tested with no database, no ML service and no real AI.
const prediction = (over = {}) => ({
  fair_low: 3000000, fair_mid: 3200000, fair_high: 3400000, confidence: 'HIGH',
  comparable_count: 80, known_model: true, trained_on: '2026-12-01', ...over,
});

function makeCtx({ llm = null, fields = {}, pred, anomaly, comparables, kb = null } = {}) {
  const traces = [];
  const saved = [];
  const steps = [];
  return {
    fields: { make: 'toyota', model: 'corolla', year: 2018, mileage: 60000, price: 3200000,
      city: 'lahore', fuel: 'petrol', transmission: 'automatic', engineCc: 1300, ...fields },
    state: {}, llm, traces, saved, steps,
    services: {
      ml: {
        predict: async () => pred || prediction(),
        anomaly: async () => anomaly || { is_anomaly: false, anomaly_score: 0.1, price_ratio: 0, km_per_year: 7500, reasons: [] },
      },
      findComparables: async () => comparables || [{ make: 'toyota', model: 'corolla', year: 2018, mileage: 55000, city: 'lahore', price: 3150000 }],
      knowledge: { forModel: async () => kb },
      saveReport: async (s) => { saved.push(s); },
    },
    trace: async (tool, fn, summarize) => { const r = await fn(); traces.push({ tool, summary: summarize(r) }); return r; },
    onStep: async (n) => { steps.push(n); },
  };
}

// script = list of responses (objects) or errors. Each llm.chat() call consumes the next one.
function scriptedLLM(script) {
  const calls = [];
  return {
    name: 'fake', calls,
    chat: async (req) => {
      calls.push(JSON.parse(JSON.stringify({ ...req, tools: req.tools ? req.tools.length : 0 })));
      const next = script.shift();
      if (next instanceof Error) throw next;
      return { text: '', toolCalls: [], raw: null, ...(next || {}) };
    },
  };
}

const call = (name) => ({ id: `${name}_x`, name, args: {} });

module.exports = { prediction, makeCtx, scriptedLLM, call };

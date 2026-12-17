const AgentTrace = require('../models/AgentTrace');

// FR-31: record every tool call (tool, summary, duration) so the app can show "How I decided".
async function traced(reportId, tool, fn, summarize) {
  const start = Date.now();
  try {
    const result = await fn();
    await AgentTrace.create({ reportId, tool, summary: summarize(result), durationMs: Date.now() - start });
    return result;
  } catch (e) {
    await AgentTrace.create({ reportId, tool, summary: `FAILED: ${e.code || e.message}`, durationMs: Date.now() - start });
    throw e;
  }
}

module.exports = { traced };

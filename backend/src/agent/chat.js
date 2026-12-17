const { guardText, numbersAreGrounded, allowedFromState } = require('./guard');
const { chatSystemPrompt } = require('./prompt');

const FALLBACK = 'I am unsure about that from this report. Please ask the seller, or have a mechanic or inspection centre check the car.';

// FR-50: answers come from the report data only (no tool calls yet). Same honesty checks as the summary.
async function answerChat({ llm, report, history, message }) {
  const past = history.map((h) => ({ role: h.role, text: h.text }));
  while (past.length && past[0].role !== 'user') past.shift(); // providers need the first turn to be the user's
  const res = await llm.chat({
    system: chatSystemPrompt(report),
    messages: [...past, { role: 'user', text: message }],
    temperature: 0.2,
  });
  const g = guardText(res.text || '');
  const allowed = allowedFromState({
    fields: report.fields, prediction: report.priceRange, flags: report.flags,
    negotiation: report.negotiation, comparables: report.comparables,
  });
  const ok = g.text && numbersAreGrounded(g.text, allowed).ok;
  return { reply: ok ? g.text : FALLBACK, grounded: !!ok };
}

module.exports = { answerChat, FALLBACK };

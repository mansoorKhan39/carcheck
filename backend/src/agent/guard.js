// Honesty guards (NFR-32, LLM-03). They are simple heuristics, not magic: they catch the obvious failures
// (says "safe", contradicts the verdict, invents big numbers) and fall back to deterministic text.
const NEGATION = /\b(not|never|cannot|can't|can not|won't|don't|no way)\b/i;
const UNSAFE = /\b(?:safe|guarantee[d]?|defect[- ]free|accident[- ]free|risk[- ]free|no (?:hidden )?(?:defects?|issues?|problems?))\b|100\s?%/i;

function guardText(text) {
  const sentences = String(text || '').split(/(?<=[.!?])\s+|\n+/).map((s) => s.trim()).filter(Boolean);
  const keep = sentences.filter((s) => !(UNSAFE.test(s) && !NEGATION.test(s)));
  return { text: keep.join(' ').trim(), removed: sentences.length - keep.length };
}

// numbers with 5+ digits (prices, km) in a text
function extractNumbers(text) {
  const out = [];
  for (const m of String(text).matchAll(/\d[\d,]*/g)) {
    const digits = m[0].replace(/,/g, '');
    if (digits.length >= 5) out.push(Number(digits));
  }
  return out;
}

// every 5+ digit number the AI writes must already exist in the data we gave it
function numbersAreGrounded(text, allowed) {
  const bad = extractNumbers(text).filter((n) => !allowed.has(n));
  return { ok: bad.length === 0, bad };
}

const VERDICT_WORDS = { GOOD_DEAL: /good deal/i, OVERPRICED: /overpriced/i, SUSPICIOUS: /suspicious/i };
function verdictMentionsOk(text, verdict) {
  return Object.entries(VERDICT_WORDS).every(([v, re]) => v === verdict || !re.test(text));
}

const VERDICT_LABEL = { GOOD_DEAL: 'Good deal', FAIR: 'Fair', OVERPRICED: 'Overpriced', SUSPICIOUS: 'Suspicious' };
const fmt = (n) => Number(n).toLocaleString('en-US');

function allowedFromState(state) {
  const blob = JSON.stringify({
    fields: state.fields, prediction: state.prediction, flags: state.flags,
    negotiation: state.negotiation, comparables: state.comparables,
  });
  return new Set(extractNumbers(blob));
}

function templateBody(state) {
  const parts = [];
  const top = (state.flags || []).slice(0, 3).map((f) => f.title);
  parts.push(top.length ? `Main red flags: ${top.join('; ')}.`
    : 'No red-flag rule was triggered, but hidden defects cannot be detected from a listing.');
  const n = state.negotiation;
  if (n && n.target) parts.push(`Suggested target price PKR ${fmt(n.target)}; do not pay more than PKR ${fmt(n.walkAway)}.`);
  else if (n && n.note) parts.push(n.note);
  return parts.join(' ');
}

// Final summary = fixed headline from real results + (AI text if it passes the checks, else template text).
function finalizeSummary({ text, state }) {
  const p = state.prediction;
  const headline = `Verdict: ${VERDICT_LABEL[state.verdict]}. Fair price range: PKR ${fmt(p.fair_low)} to PKR ${fmt(p.fair_high)} (confidence ${p.confidence}).`;
  let body = '';
  let source = 'template';
  if (text && text.trim()) {
    const g = guardText(text);
    if (g.text && verdictMentionsOk(g.text, state.verdict) && numbersAreGrounded(g.text, allowedFromState(state)).ok) {
      body = g.text;
      source = 'llm';
    }
  }
  if (!body) body = templateBody(state);
  let out = `${headline} ${body}`;
  if (p.confidence === 'LOW') out += ' I am unsure about the price: there are too few similar listings, so treat the range as a rough guide.';
  if (!/mechanic|inspection/i.test(out)) out += ' Get a mechanic or inspection centre to check the car before payment.';
  return { text: out, source };
}

const okDraft = (v) => typeof v === 'string' && v.trim().length >= 20 && v.length <= 1500;

// AI-written seller messages must pass the same checks, otherwise we use the template.
function validateDrafts(candidate, allowed) {
  if (!candidate || !okDraft(candidate.en) || !okDraft(candidate.romanUrdu)) return null;
  for (const key of ['en', 'romanUrdu']) {
    const g = guardText(candidate[key]);
    if (g.removed > 0) return null;
    if (!numbersAreGrounded(candidate[key], allowed).ok) return null;
  }
  const out = { en: candidate.en, romanUrdu: candidate.romanUrdu };
  // Roman Pashto is optional: it is kept only if it passes the same checks (it still needs a native speaker's review).
  const ps = candidate.romanPashto;
  if (okDraft(ps) && guardText(ps).removed === 0 && numbersAreGrounded(ps, allowed).ok) out.romanPashto = ps;
  return out;
}

module.exports = { guardText, extractNumbers, numbersAreGrounded, verdictMentionsOk, finalizeSummary, validateDrafts, allowedFromState };

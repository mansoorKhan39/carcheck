// LLMs often wrap JSON in ```json fences or add a sentence. Pull the JSON object out.
function extractJson(text) {
  if (typeof text !== 'string') throw new SyntaxError('no text');
  const s = text.trim().replace(/^```(?:json)?\s*/i, '').replace(/```\s*$/, '').trim();
  try { return JSON.parse(s); } catch (e) { /* try the slice below */ }
  const start = s.indexOf('{');
  const end = s.lastIndexOf('}');
  if (start >= 0 && end > start) return JSON.parse(s.slice(start, end + 1));
  throw new SyntaxError('no JSON object found');
}
module.exports = { extractJson };

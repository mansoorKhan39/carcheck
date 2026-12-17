const { extractJson } = require('../../llm/json');
const { PARSE_SYSTEM_PROMPT } = require('../prompt');

// LLM-01: the AI's JSON is validated field by field. A field that is missing or out of range is dropped,
// and the user fills it in on the review screen (FR-14). Invalid JSON is retried once, then PARSE_FAILED.
const str = (v) => (typeof v === 'string' && v.trim() ? v.trim().slice(0, 60) : undefined);
const int = (min, max) => (v) => {
  const n = typeof v === 'string' ? Number(v.replace(/,/g, '')) : v;
  return Number.isInteger(n) && n >= min && n <= max ? n : undefined;
};
const SPEC = {
  make: str, model: str, year: int(1990, 2027), mileage: int(0, 1_000_000), price: int(1, 100_000_000),
  city: str, fuel: str, transmission: str, engineCc: int(600, 6000),
};

function validate(obj) {
  if (!obj || typeof obj !== 'object' || Array.isArray(obj)) throw new TypeError('not an object');
  const fields = {};
  for (const [key, check] of Object.entries(SPEC)) {
    const v = check(obj[key]);
    if (v !== undefined) fields[key] = v;
  }
  return fields;
}

module.exports = {
  name: 'parse_listing',
  description: 'Extract car details from pasted listing text. Called by the review step, not by the report agent.',
  exposed: false,
  async run(ctx, { text }) {
    const messages = [{ role: 'user', text }];
    let fields = null;
    for (let attempt = 0; attempt < 2 && !fields; attempt++) {
      const res = await ctx.llm.chat({ system: PARSE_SYSTEM_PROMPT, messages, json: true, temperature: 0 });
      try {
        fields = validate(extractJson(res.text));
      } catch (e) {
        messages.push({ role: 'assistant', text: res.text || '' });
        messages.push({ role: 'user', text: 'That was not a valid JSON object. Reply with the JSON object only.' });
      }
    }
    if (!fields) throw Object.assign(new Error('PARSE_FAILED'), { status: 422, code: 'PARSE_FAILED' });
    return { fields, missing: Object.keys(SPEC).filter((k) => fields[k] === undefined) };
  },
  summarize: (r) => `${Object.keys(r.fields).length} fields extracted, ${r.missing.length} missing`,
};

const test = require('node:test');
const assert = require('node:assert');
const { answerChat, FALLBACK } = require('../src/agent/chat');
const parseListing = require('../src/agent/tools/parse_listing');
const { scriptedLLM } = require('../testlib/fakes');

const report = {
  fields: { make: 'toyota', model: 'corolla', year: 2018, mileage: 60000, price: 3200000 },
  verdict: 'FAIR', priceRange: { low: 3000000, high: 3400000 }, confidence: 'HIGH',
  flags: [{ title: 'Missing detail: city', severity: 'MEDIUM', confidence: 'HIGH', evidence: 'The listing does not state the city.' }],
  negotiation: { target: 3100000, walkAway: 3200000 }, comparables: [{ price: 3150000 }], checklist: [{ group: 'Body' }], summary: 's',
};

test('chat: a grounded answer is returned; history is cleaned to start with the user', async () => {
  const llm = scriptedLLM([{ text: 'The fair range is PKR 3,000,000 to PKR 3,400,000. Ask the seller which city it is registered in.' }]);
  const out = await answerChat({ llm, report, history: [{ role: 'assistant', text: 'old' }, { role: 'user', text: 'q' }, { role: 'assistant', text: 'a' }], message: 'Is the price fair?' });
  assert.strictEqual(out.grounded, true);
  assert.match(out.reply, /fair range/);
  assert.strictEqual(llm.calls[0].messages[0].role, 'user');
  assert.strictEqual(llm.calls[0].messages[llm.calls[0].messages.length - 1].text, 'Is the price fair?');
  assert.match(llm.calls[0].system, /REPORT DATA/);
});

test('chat: invented repair cost is blocked', async () => {
  const llm = scriptedLLM([{ text: 'A repaint usually costs PKR 150,000 so you can negotiate.' }]);
  const out = await answerChat({ llm, report, history: [], message: 'What if it was repainted?' });
  assert.strictEqual(out.reply, FALLBACK);
  assert.strictEqual(out.grounded, false);
});

test('chat: "this car is safe" is removed; if nothing is left we say we are unsure', async () => {
  const llm = scriptedLLM([{ text: 'This car is safe.' }]);
  const out = await answerChat({ llm, report, history: [], message: 'Is it safe?' });
  assert.strictEqual(out.reply, FALLBACK);
});

// ---------- parse_listing ----------
test('parse: fenced JSON is accepted, strings are cleaned, bad fields are dropped and reported missing', async () => {
  const llm = scriptedLLM([{ text: '```json\n{"make":"Toyota","model":"Corolla","year":1800,"mileage":"45,000","price":3200000,"city":null,"fuel":"Petrol","transmission":"","engineCc":1300}\n```' }]);
  const out = await parseListing.run({ llm }, { text: 'Corolla for sale' });
  assert.deepStrictEqual(out.fields, { make: 'Toyota', model: 'Corolla', mileage: 45000, price: 3200000, fuel: 'Petrol', engineCc: 1300 });
  assert.deepStrictEqual(out.missing.sort(), ['city', 'transmission', 'year']);
  assert.strictEqual(llm.calls[0].json, true);
});

test('parse: invalid JSON is retried once, then it works', async () => {
  const llm = scriptedLLM([{ text: 'Sorry, I cannot' }, { text: '{"make":"Honda","model":"Civic","year":2016}' }]);
  const out = await parseListing.run({ llm }, { text: 'Civic 2016' });
  assert.strictEqual(out.fields.make, 'Honda');
  assert.strictEqual(llm.calls.length, 2);
  assert.match(llm.calls[1].messages[llm.calls[1].messages.length - 1].text, /valid JSON/);
});

test('parse: two invalid answers give PARSE_FAILED (422)', async () => {
  const llm = scriptedLLM([{ text: 'nope' }, { text: 'still nope' }]);
  await assert.rejects(parseListing.run({ llm }, { text: 'x' }), (e) => e.code === 'PARSE_FAILED' && e.status === 422);
});

test('parse: JSON that is not an object is treated as invalid', async () => {
  const llm = scriptedLLM([{ text: '[1,2,3]' }, { text: '{"make":"Kia"}' }]);
  const out = await parseListing.run({ llm }, { text: 'x' });
  assert.deepStrictEqual(out.fields, { make: 'Kia' });
});

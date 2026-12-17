const test = require('node:test');
const assert = require('node:assert');
const { buildSellerQuestions } = require('../src/rules/questions');
const { templateMessages } = require('../src/rules/messages');
const { buildFlags } = require('../src/rules/flags');

const fields = { make: 'toyota', model: 'corolla', year: 2018, mileage: 60000, price: 3200000, city: '', fuel: 'petrol', transmission: 'manual', engineCc: 1300 };
const prediction = { confidence: 'HIGH', known_model: true, comparable_count: 80 };

test('missing city adds a city question first; base questions follow; no duplicates', () => {
  const flags = buildFlags({ fields, prediction, anomaly: { reasons: [] } });
  const q = buildSellerQuestions(fields, flags);
  assert.strictEqual(q[0].key, 'q_city');
  assert.ok(q.some((x) => x.key === 'accident'));
  assert.strictEqual(new Set(q.map((x) => x.key)).size, q.length);
  assert.ok(q.length <= 12);
});

test('anomaly flags add their own questions', () => {
  const flags = buildFlags({ fields: { ...fields, city: 'lahore' }, prediction,
    anomaly: { reasons: [{ code: 'MILEAGE_TOO_LOW_FOR_AGE', severity: 'MEDIUM', evidence: 'x' }] } });
  assert.ok(buildSellerQuestions(fields, flags).some((x) => x.key === 'q_km'));
});

test('template message has the offer when a target exists, and none when it does not', () => {
  const questions = buildSellerQuestions(fields, []);
  const withTarget = templateMessages({ fields, negotiation: { target: 3100000 }, questions });
  assert.match(withTarget.en, /3,100,000/);
  assert.match(withTarget.romanUrdu, /Assalam o Alaikum/);
  assert.match(withTarget.en, /mechanic/);
  const without = templateMessages({ fields, negotiation: { target: null }, questions });
  assert.doesNotMatch(without.en, /offer/);
  assert.doesNotMatch(without.romanUrdu, /de sakta/);
});

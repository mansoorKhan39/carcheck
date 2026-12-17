const test = require('node:test');
const assert = require('node:assert');
const { buildFlags } = require('../src/rules/flags');

const fields = { make: 'toyota', model: 'corolla', year: 2018, mileage: 60000, price: 3_000_000, city: 'lahore', fuel: 'petrol', transmission: 'automatic', engineCc: 1300 };
const prediction = { confidence: 'HIGH', known_model: true, comparable_count: 80 };

test('complete listing and no anomaly gives no flags', () =>
  assert.deepStrictEqual(buildFlags({ fields, prediction, anomaly: { reasons: [] } }), []));

test('missing city is flagged with evidence', () => {
  const f = buildFlags({ fields: { ...fields, city: '' }, prediction, anomaly: { reasons: [] } });
  assert.strictEqual(f.length, 1);
  assert.strictEqual(f[0].code, 'MISSING_DETAIL');
  assert.strictEqual(f[0].severity, 'MEDIUM');
  assert.match(f[0].evidence, /city/);
});

test('"unknown" counts as missing', () => {
  const f = buildFlags({ fields: { ...fields, fuel: 'Unknown' }, prediction, anomaly: { reasons: [] } });
  assert.strictEqual(f[0].title, 'Missing detail: fuel type');
});

test('ML reasons keep their evidence and get the model confidence', () => {
  const reasons = [{ code: 'PRICE_FAR_BELOW_RANGE', severity: 'HIGH', evidence: 'Price is 45% below...' }];
  const f = buildFlags({ fields, prediction: { ...prediction, confidence: 'MEDIUM' }, anomaly: { reasons } });
  assert.strictEqual(f[0].confidence, 'MEDIUM');
  assert.strictEqual(f[0].evidence, 'Price is 45% below...');
});

test('unknown model gives UNKNOWN_MODEL flag', () => {
  const f = buildFlags({ fields, prediction: { confidence: 'LOW', known_model: false, comparable_count: 0 }, anomaly: { reasons: [] } });
  assert.strictEqual(f[0].code, 'UNKNOWN_MODEL');
});

test('flags are sorted HIGH before MEDIUM before LOW', () => {
  const f = buildFlags({
    fields: { ...fields, city: '', fuel: '' }, prediction,
    anomaly: { reasons: [{ code: 'PRICE_FAR_BELOW_RANGE', severity: 'HIGH', evidence: 'x' }] },
  });
  assert.deepStrictEqual(f.map((x) => x.severity), ['HIGH', 'MEDIUM', 'LOW']);
});

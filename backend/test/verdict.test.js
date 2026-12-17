const test = require('node:test');
const assert = require('node:assert');
const { decideVerdict } = require('../src/rules/verdict');

const range = { low: 3_000_000, high: 3_400_000 };

test('price inside range is FAIR', () => assert.strictEqual(decideVerdict({ price: 3_200_000, range }), 'FAIR'));
test('exactly at low and high is FAIR', () => {
  assert.strictEqual(decideVerdict({ price: 3_000_000, range }), 'FAIR');
  assert.strictEqual(decideVerdict({ price: 3_400_000, range }), 'FAIR');
});
test('slightly below range is GOOD_DEAL', () => assert.strictEqual(decideVerdict({ price: 2_800_000, range }), 'GOOD_DEAL'));
test('slightly above range (within 5%) is still FAIR', () => assert.strictEqual(decideVerdict({ price: 3_500_000, range }), 'FAIR'));
test('far above range is OVERPRICED', () => assert.strictEqual(decideVerdict({ price: 4_200_000, range }), 'OVERPRICED'));
test('price 40% below estimate is SUSPICIOUS', () => assert.strictEqual(decideVerdict({ price: 1_900_000, range }), 'SUSPICIOUS'));
test('ML ratio of -30% is SUSPICIOUS even if range looks wide', () =>
  assert.strictEqual(decideVerdict({ price: 2_900_000, range, anomaly: { priceRatio: -0.31 } }), 'SUSPICIOUS'));
test('anomaly with reasons is SUSPICIOUS even at a fair price', () =>
  assert.strictEqual(decideVerdict({ price: 3_200_000, range, anomaly: { isAnomaly: true, priceRatio: 0, reasonCodes: ['MILEAGE_TOO_LOW_FOR_AGE'] } }), 'SUSPICIOUS'));
test('anomaly without reasons alone does not make it SUSPICIOUS', () =>
  assert.strictEqual(decideVerdict({ price: 3_200_000, range, anomaly: { isAnomaly: true, priceRatio: 0, reasonCodes: [] } }), 'FAIR'));
test('same input always gives same output (pure)', () => {
  const a = decideVerdict({ price: 3_900_000, range });
  for (let i = 0; i < 50; i++) assert.strictEqual(decideVerdict({ price: 3_900_000, range }), a);
});

// adversarial inputs must throw, never return a guess
for (const bad of [0, -5, NaN, Infinity, '3200000', null, undefined]) {
  test(`bad price ${String(bad)} throws`, () => assert.throws(() => decideVerdict({ price: bad, range }), TypeError));
}
for (const badRange of [null, {}, { low: 5, high: 1 }, { low: 0, high: 10 }, { low: NaN, high: 10 }]) {
  test(`bad range ${JSON.stringify(badRange)} throws`, () =>
    assert.throws(() => decideVerdict({ price: 100, range: badRange }), TypeError));
}

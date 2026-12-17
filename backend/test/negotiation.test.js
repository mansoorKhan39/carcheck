const test = require('node:test');
const assert = require('node:assert');
const { computeNegotiation } = require('../src/rules/negotiation');

const range = { low: 3_000_000, mid: 3_200_000, high: 3_400_000 };

test('overpriced car: target below mid, walk-away at top of range', () => {
  const r = computeNegotiation({ price: 4_000_000, range, flags: [], verdict: 'OVERPRICED' });
  assert.ok(r.target <= range.mid);
  assert.strictEqual(r.walkAway, range.high);
});

test('more severe flags lower the target (until the floor)', () => {
  const none = computeNegotiation({ price: 3_900_000, range, flags: [], verdict: 'OVERPRICED' });
  const many = computeNegotiation({ price: 3_900_000, range, flags: [{ severity: 'HIGH' }, { severity: 'HIGH' }, { severity: 'MEDIUM' }], verdict: 'OVERPRICED' });
  assert.ok(many.target < none.target);
});

test('target never goes below 95% of the low end', () => {
  const flags = Array(20).fill({ severity: 'HIGH' });
  const r = computeNegotiation({ price: 4_500_000, range, flags, verdict: 'OVERPRICED' });
  assert.ok(r.target >= Math.round(range.low * 0.95 / 10000) * 10000);
  assert.ok(r.flagDiscount <= 0.15);
});

test('target is never above walk-away, and walk-away never above asking price', () => {
  for (const price of [2_500_000, 3_000_000, 3_300_000, 3_400_000, 3_600_000, 5_000_000]) {
    const r = computeNegotiation({ price, range, flags: [{ severity: 'LOW' }], verdict: 'FAIR' });
    assert.ok(r.target <= r.walkAway, `price ${price}`);
    assert.ok(r.walkAway <= price, `price ${price}`);
  }
});

test('cheap asking price: target is the asking price itself', () => {
  const r = computeNegotiation({ price: 2_900_000, range, flags: [], verdict: 'GOOD_DEAL' });
  assert.strictEqual(r.target, 2_900_000);
});

test('SUSPICIOUS gives no price, only a warning', () => {
  const r = computeNegotiation({ price: 1_000_000, range, flags: [], verdict: 'SUSPICIOUS' });
  assert.strictEqual(r.target, null);
  assert.match(r.note, /SUSPICIOUS/);
});

test('bad input throws', () => {
  assert.throws(() => computeNegotiation({ price: -1, range, verdict: 'FAIR' }), TypeError);
});

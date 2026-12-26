const test = require('node:test');
const assert = require('node:assert');
const { computeCondition, bandFor } = require('../src/rules/condition');
const { buildOwnerPoints } = require('../src/rules/ownerPoints');
const { SHOTS } = require('../src/rules/shots');

const range = { low: 3500000, mid: 4300000, high: 5500000 };
const clear = (type, issues = []) => ({ type, quality: 'GOOD', status: issues.length ? 'ISSUE' : 'OK', issues });
const fullSet = (extra = {}) => ['front', 'rear', 'left', 'right', 'engine', 'tyre_fl', 'tyre_fr', 'interior', 'dashboard'].map((t) => clear(t, extra[t] || []));

test('bands come from the model range: better condition means a higher part of it', () => {
  const a = bandFor('A', range), b = bandFor('B', range), c = bandFor('C', range), d = bandFor('D', range);
  assert.deepStrictEqual(a, { low: 4300000, high: 5500000 });
  assert.deepStrictEqual(c, { low: 3500000, high: 4300000 });
  assert.ok(d.high < c.high && d.low < c.low);
  assert.ok(b.low > c.low && b.high < a.high);
});
test('all parts covered and nothing wrong gives grade A; the price is compared with the band', () => {
  const c = computeCondition({ findings: fullSet(), priceRange: range, price: 4300000 });
  assert.strictEqual(c.grade, 'A');
  assert.strictEqual(c.coverage, 1);
  assert.strictEqual(c.priceVerdict, 'WITHIN');
  assert.strictEqual(computeCondition({ findings: fullSet(), priceRange: range, price: 6000000 }).priceVerdict, 'ABOVE');
  assert.strictEqual(computeCondition({ findings: fullSet(), priceRange: range, price: 3000000 }).priceVerdict, 'BELOW');
});
test('problems lower the grade and the band', () => {
  const some = computeCondition({ findings: fullSet({ front: [{ label: 'scratch', severity: 'MEDIUM' }], engine: [{ label: 'oil_leak', severity: 'HIGH' }] }), priceRange: range, price: 4300000 });
  assert.strictEqual(some.grade, 'C'); // 2 + 3 = 5 points
  assert.ok(some.band.high <= 4300000);
  assert.strictEqual(computeCondition({ findings: fullSet({ front: [{ label: 'scratch', severity: 'MEDIUM' }], engine: [{ label: 'oil_leak', severity: 'HIGH' }] }), priceRange: range, price: 4600000 }).priceVerdict, 'ABOVE');
  const bad = computeCondition({ findings: fullSet({ front: [{ label: 'scratch', severity: 'HIGH' }, { label: 'rust', severity: 'HIGH' }], rear: [{ label: 'scratch', severity: 'HIGH' }], engine: [{ label: 'oil_leak', severity: 'HIGH' }] }), priceRange: range, price: 4300000 });
  assert.strictEqual(bad.grade, 'D');
});
test('not enough clear photos: no condition price and the message says what is missing', () => {
  const c = computeCondition({ findings: [clear('front'), clear('engine')], priceRange: range, price: 4300000 });
  assert.strictEqual(c.grade, 'NOT_ENOUGH');
  assert.strictEqual(c.band, undefined);
  assert.match(c.message, /Add clear photos of/);
  // retake photos do not count
  const retake = fullSet().map((f) => ({ ...f, quality: 'RETAKE' }));
  assert.strictEqual(computeCondition({ findings: retake, priceRange: range, price: 4300000 }).grade, 'NOT_ENOUGH');
});
test('partial coverage can never be grade A', () => {
  const c = computeCondition({ findings: ['front', 'rear', 'left', 'engine', 'dashboard'].map((t) => clear(t)), priceRange: range, price: 4300000 });
  assert.strictEqual(c.coverage, 0.6);
  assert.strictEqual(c.grade, 'B');
});
test('owner points: photo problems come first, prices are written in plain English, no other languages', () => {
  const p = buildOwnerPoints({
    fields: { make: 'toyota', model: 'corolla', year: 2018, mileage: 60000, price: 4300000, city: 'Lahore', fuel: 'petrol', transmission: 'manual', engineCc: 1300 },
    flags: [], priceRange: range,
    findings: [{ type: 'left', quality: 'GOOD', issues: [{ label: 'paint_mismatch', severity: 'MEDIUM' }] }, { type: 'odometer', quality: 'GOOD', issues: [{ label: 'odometer_mismatch', severity: 'HIGH' }] }],
    condition: { grade: 'C', gradeText: 'Fair, with several issues', band: { low: 3500000, high: 4300000 }, priceVerdict: 'WITHIN' },
    negotiation: { target: 3900000, walkAway: 4300000, walkAwayReason: 'Because the car is cheap.' },
  });
  assert.match(p.ask[0] + p.ask[1], /repainted or replaced/);
  assert.ok(p.ask.some((q) => /odometer shows a different number/.test(q)));
  assert.ok(p.price.some((x) => /PKR 3,500,000 to PKR 4,300,000/.test(x)));
  assert.ok(p.price.some((x) => /Start your offer at about PKR 3,900,000/.test(x)));
  assert.ok(p.price.some((x) => /Do not pay more than PKR 4,300,000. Because the car is cheap\./.test(x)));
  assert.ok(p.price.some((x) => /own mechanic/.test(x)));
  assert.ok(p.ask.length <= 14);
});
test('the shot list is consistent', () => {
  assert.strictEqual(new Set(SHOTS.map((s) => s.id)).size, SHOTS.length);
  assert.ok(SHOTS.every((s) => s.title && s.guide && s.family));
});

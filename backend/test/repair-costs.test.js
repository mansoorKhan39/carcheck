const test = require('node:test');
const assert = require('node:assert');
const { buildRepairs } = require('../src/rules/repairCosts');
const { computeCondition } = require('../src/rules/condition');
const { keywordIssues } = require('../src/services/describe');

const f = (type, ...issues) => ({ type, quality: 'GOOD', issues });
const dent = (component, severity = 'LOW') => ({ label: 'dent', severity, component });
const range = { low: 3200000, mid: 3640000, high: 4000000 };

test('minor door dent gets the minor rate', () => {
  const [r] = buildRepairs([f('owner_text', dent('front door'))]);
  assert.deepStrictEqual([r.work, r.min, r.max], ['Front door dent', 2000, 8000]);
});

test('the same part from text and photo is counted once', () => {
  const r = buildRepairs([f('owner_text', dent('door')), f('left', dent('front_door'))]);
  assert.strictEqual(r.length, 1);
  assert.strictEqual(r[0].component, 'Front left door');
});

test('two different doors are counted separately', () => {
  assert.strictEqual(buildRepairs([f('left', dent('front_door')), f('right', dent('front_door'))]).length, 2);
});

test('unknown part or unpriced problem says cost not available', () => {
  const r = buildRepairs([f('owner_text', dent(''), { label: 'engine or gearbox problem', severity: 'HIGH' })]);
  assert.deepStrictEqual(r.map((x) => x.available), [false, false]);
});

test('accident is not mistaken for a dent', () => {
  const [r] = buildRepairs([f('owner_text', { label: 'accident damage', severity: 'HIGH' })]);
  assert.strictEqual(r.available, false);
});

test('a dent does not change the market-based estimate', () => {
  const c = computeCondition({ findings: [f('owner_text', dent('front door', 'HIGH'))], priceRange: range, price: 3600000 });
  assert.strictEqual(c.points, 0);
  assert.strictEqual(c.estimate, 3640000);
  assert.strictEqual(c.repairs[0].openEnded, true);
});

test('keyword fallback finds the dented part, and respects "no dent"', () => {
  assert.strictEqual(buildRepairs([f('owner_text', ...keywordIssues('door per dent hai'))])[0].work, 'Door dent');
  assert.deepStrictEqual(keywordIssues('no dent'), []);
});

test('a new update is added to the earlier ones, repeats counted once', () => {
  const { mergeIssues } = require('../src/services/describe');
  const first = mergeIssues([], [dent('front door')]);
  const second = mergeIssues(first, [{ label: 'scratch', severity: 'LOW', component: 'rear bumper' }]);
  assert.strictEqual(second.length, 2);
  const again = mergeIssues(second, [{ label: 'dent on door', severity: 'MEDIUM', component: 'front door' }]);
  assert.strictEqual(again.length, 2);
  assert.strictEqual(again[0].severity, 'MEDIUM');
});

test('adding a problem never raises the estimate', () => {
  for (const [low, mid, high] of [[3100000, 3520000, 3600000], [3000000, 3500000, 4000000], [2000000, 2100000, 3000000]]) {
    let last = Infinity;
    for (let n = 0; n <= 12; n += 1) {
      const issues = Array.from({ length: n }, (_, i) => ({ label: `scratch ${i}`, severity: 'LOW' }));
      const c = computeCondition({ findings: [f('owner_text', ...issues)], priceRange: { low, mid, high }, price: mid });
      assert.ok(c.estimate <= last && c.estimate >= c.band.low && c.estimate <= c.band.high);
      last = c.estimate;
    }
  }
});

test('AI percentages are used within limits, with a backup', () => {
  const { percentFor } = require('../src/rules/valueImpact');
  assert.strictEqual(percentFor({ severity: 'HIGH', impactPct: 8 }), 8);
  assert.strictEqual(percentFor({ severity: 'HIGH', impactPct: 90 }), 10);
  assert.strictEqual(percentFor({ severity: 'MEDIUM' }), 3);
  const c = computeCondition({ findings: [f('owner_text', { label: 'gearbox problem', severity: 'HIGH', impactPct: 8 })], priceRange: range, price: 3600000 });
  assert.strictEqual(c.estimate, 3350000);
});

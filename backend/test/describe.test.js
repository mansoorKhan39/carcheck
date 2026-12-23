const test = require('node:test');
const assert = require('node:assert');
const { keywordIssues } = require('../src/services/describe');
const { computeCondition } = require('../src/rules/condition');

const priceRange = { low: 3000000, mid: 4000000, high: 5000000 };
const told = (issues) => [{ type: 'owner_text', quality: 'GOOD', issues }];

test('negated problems are not counted', () => {
  assert.deepStrictEqual(keywordIssues('no accident, engine theek hai'), []);
  assert.strictEqual(keywordIssues('bumper par dent hai').length, 1);
});

test('a description alone gives an estimate, lower when there are problems', () => {
  const good = computeCondition({ findings: told([]), priceRange, price: 4300000 });
  const bad = computeCondition({ findings: told([{ severity: 'HIGH' }, { severity: 'HIGH' }, { severity: 'MEDIUM' }]), priceRange, price: 4300000 });
  assert.strictEqual(good.basis, 'DESCRIPTION');
  assert.notStrictEqual(good.grade, 'A'); // words alone never give "excellent"
  assert.ok(bad.estimate < good.estimate);
});

const test = require('node:test');
const assert = require('node:assert');
const { monthKey } = require('../src/rules/quota');
const { parseCsv } = require('../src/utils/csv');

test('month key uses Pakistan time', () => {
  assert.strictEqual(monthKey(new Date('2026-12-15T10:00:00Z')), '2026-12');
  // 20:00 UTC on Dec 31 is already 01:00 on Jan 1 in Pakistan
  assert.strictEqual(monthKey(new Date('2026-12-31T20:00:00Z')), '2027-01');
  assert.strictEqual(monthKey(new Date('2026-12-31T18:59:00Z')), '2026-12');
});

test('csv parser handles quotes, commas and blank lines', () => {
  const rows = parseCsv('make,model,city\ntoyota,"corolla, gli",lahore\n\nhonda,civic,karachi\n');
  assert.strictEqual(rows.length, 2);
  assert.strictEqual(rows[0].model, 'corolla, gli');
  assert.strictEqual(rows[1].city, 'karachi');
});

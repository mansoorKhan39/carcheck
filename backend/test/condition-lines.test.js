const test = require('node:test');
const assert = require('node:assert');
const { conditionLines } = require('../src/utils/conditionLines');
const { keywordIssues } = require('../src/services/describe');

test('keeps only the condition words of an ad', () => {
  const ad = 'Toyota Corolla 2018, Lahore registered. Price 36.5 lakh\nFront door dent, engine genuine. Call 0300 1234567';
  assert.strictEqual(conditionLines(ad), 'Front door dent, engine genuine');
});

test('good news is not counted as a problem', () => {
  assert.deepStrictEqual(keywordIssues('engine genuine, suspension smooth'), []);
});

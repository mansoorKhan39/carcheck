const test = require('node:test');
const assert = require('node:assert');
const { extractJson } = require('../src/llm/json');
const { guardText, extractNumbers, numbersAreGrounded, verdictMentionsOk, validateDrafts } = require('../src/agent/guard');
const { isOnlyUrl } = require('../src/utils/url');

test('extractJson: plain, fenced, and with chatter around it', () => {
  assert.deepStrictEqual(extractJson('{"a":1}'), { a: 1 });
  assert.deepStrictEqual(extractJson('```json\n{"a":1}\n```'), { a: 1 });
  assert.deepStrictEqual(extractJson('Sure! Here it is: {"a":{"b":2}} hope that helps'), { a: { b: 2 } });
});
test('extractJson throws when there is no JSON', () => {
  assert.throws(() => extractJson('no json here'), SyntaxError);
  assert.throws(() => extractJson(null), SyntaxError);
});

test('guardText removes "safe" claims but keeps honest negations', () => {
  const g = guardText('This car is safe to buy. The price looks fair. I cannot say the car is safe. It is accident-free.');
  assert.strictEqual(g.removed, 2);
  assert.match(g.text, /price looks fair/);
  assert.match(g.text, /cannot say the car is safe/);
  assert.doesNotMatch(g.text, /safe to buy/);
  assert.doesNotMatch(g.text, /accident-free/);
});
test('guardText: the word "safety" is not a claim', () => assert.strictEqual(guardText('Check the safety belts.').removed, 0));

test('extractNumbers only returns 5+ digit numbers', () => {
  assert.deepStrictEqual(extractNumbers('PKR 3,200,000, 60000 km, year 2018, 15 minutes'), [3200000, 60000]);
});
test('numbersAreGrounded accepts known numbers and rejects invented ones', () => {
  const allowed = new Set([3200000, 60000]);
  assert.strictEqual(numbersAreGrounded('Price PKR 3,200,000 and 60,000 km', allowed).ok, true);
  const r = numbersAreGrounded('Worth PKR 4,100,000', allowed);
  assert.strictEqual(r.ok, false);
  assert.deepStrictEqual(r.bad, [4100000]);
});
test('verdictMentionsOk catches a contradicting verdict word', () => {
  assert.strictEqual(verdictMentionsOk('This is a good deal.', 'OVERPRICED'), false);
  assert.strictEqual(verdictMentionsOk('This is overpriced.', 'OVERPRICED'), true);
  assert.strictEqual(verdictMentionsOk('Looks fair.', 'FAIR'), true);
});

test('validateDrafts accepts good drafts and rejects unsafe, invented or too-short ones', () => {
  const allowed = new Set([3200000]);
  const good = { en: 'Assalam o Alaikum, I can offer around PKR 3,200,000 if all is fine.', romanUrdu: 'Assalam o Alaikum, main taqreeban PKR 3,200,000 de sakta hoon.' };
  assert.deepStrictEqual(validateDrafts(good, allowed), good);
  assert.strictEqual(validateDrafts({ ...good, en: 'Assalam o Alaikum, I will offer PKR 2,999,999 only.' }, allowed), null);
  assert.strictEqual(validateDrafts({ ...good, en: 'Assalam o Alaikum, the car is safe so I will buy it.' }, allowed), null);
  assert.strictEqual(validateDrafts({ en: 'hi', romanUrdu: 'salam' }, allowed), null);
  assert.strictEqual(validateDrafts(null, allowed), null);
});

test('isOnlyUrl: a bare link is refused, text with a link is fine (FR-12)', () => {
  assert.strictEqual(isOnlyUrl('https://www.example.com/car/123'), true);
  assert.strictEqual(isOnlyUrl('  http://x.pk/a  '), true);
  assert.strictEqual(isOnlyUrl('Corolla 2018 for sale, see https://x.pk/a'), false);
});

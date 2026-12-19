const test = require('node:test');
const assert = require('node:assert');
const { analyzeXray, normalizeBox } = require('../src/services/xray');
const { analyzePhoto } = require('../src/services/photoCheck');
const { buildFlags } = require('../src/rules/flags');
const { validateDrafts } = require('../src/agent/guard');

const fields = { make: 'toyota', model: 'corolla', year: 2018, mileage: 60000, price: 4300000 };
const llmSaying = (obj) => ({ vision: async () => ({ text: JSON.stringify(obj) }) });
const run = (obj) => analyzeXray({ llm: llmSaying(obj), fields, imageBase64: 'x'.repeat(200), mime: 'image/jpeg' });

test('xray: boxes are converted to fractions and bad boxes are dropped', async () => {
  const out = await run({
    isPersonalDocument: false, usable: true, summary: 'Possible dent on the front door.', confidence: 'medium',
    detections: [
      { label: 'dent', severity: 'medium', confidence: 'high', box_2d: [200, 100, 400, 300] },
      { label: 'scratch', severity: 'low', confidence: 'low', box_2d: [10, 10, 12, 12] },          // too small
      { label: 'rust', severity: 'low', confidence: 'low', box_2d: [0, 0, 1000, 1000] },           // whole photo
      { label: 'dent', severity: 'low', confidence: 'low', box_2d: ['a', 1, 2, 3] },               // not numbers
      { label: 'ufo', severity: 'weird', confidence: 'x', box_2d: [500, 500, 600, 700] },          // unknown label
    ],
  });
  assert.strictEqual(out.status, 'ISSUE');
  assert.strictEqual(out.detections.length, 2);
  assert.deepStrictEqual(out.detections[0].box, { x: 0.1, y: 0.2, w: 0.2, h: 0.2 });
  assert.strictEqual(out.detections[1].label, 'other');
  assert.strictEqual(out.detections[1].severity, 'LOW');
});
test('xray: no detections means OK ("nothing visible"), unclear photo means UNCLEAR with no boxes', async () => {
  const ok = await run({ isPersonalDocument: false, usable: true, summary: '', confidence: 'HIGH', detections: [] });
  assert.strictEqual(ok.status, 'OK');
  assert.match(ok.summary, /Hidden damage cannot be seen/);
  const bad = await run({ isPersonalDocument: false, usable: false, summary: '', detections: [{ label: 'dent', box_2d: [100, 100, 300, 300] }] });
  assert.strictEqual(bad.status, 'UNCLEAR');
  assert.deepStrictEqual(bad.detections, []);
  assert.strictEqual(bad.confidence, 'LOW');
});
test('xray: personal document is rejected, "safe" claims are removed, no AI gives AI_NOT_CONFIGURED', async () => {
  await assert.rejects(run({ isPersonalDocument: true }), (e) => e.code === 'PERSONAL_DOCUMENT');
  const out = await run({ isPersonalDocument: false, usable: true, summary: 'The body is safe to buy. Possible scratch on the bumper.', confidence: 'HIGH', detections: [] });
  assert.doesNotMatch(out.summary, /safe to buy/);
  await assert.rejects(analyzeXray({ llm: null, fields, imageBase64: 'x', mime: 'image/jpeg' }), (e) => e.code === 'AI_NOT_CONFIGURED');
  assert.strictEqual(normalizeBox([1, 2]), null);
});
test('photo findings carry a status', async () => {
  const llm = llmSaying({ isPersonalDocument: false, usable: true, finding: 'Oil is visible near the cap.', confidence: 'MEDIUM', status: 'issue' });
  const f = await analyzePhoto({ llm, fields, type: 'engine', imageBase64: 'x'.repeat(200), mime: 'image/jpeg' });
  assert.strictEqual(f.status, 'ISSUE');
});
test('NCP cars: a low price is not a flag and not suspicious; normal cars keep the old behaviour', () => {
  const { decideVerdict } = require('../src/rules/verdict');
  const range = { low: 3500000, mid: 4300000, high: 5500000 };
  // a car at 2.2M (about -49% of the middle of the range)
  assert.strictEqual(decideVerdict({ price: 2200000, range, anomaly: { priceRatio: -0.49, reasonCodes: ['PRICE_FAR_BELOW_RANGE'], isAnomaly: true } }), 'SUSPICIOUS');
  assert.strictEqual(decideVerdict({ price: 2200000, range, ncp: true, anomaly: { priceRatio: -0.49, reasonCodes: [], isAnomaly: false } }), 'FAIR');
  assert.strictEqual(decideVerdict({ price: 6500000, range, ncp: true, anomaly: { reasonCodes: [], isAnomaly: false } }), 'OVERPRICED');
  const base = { fields: { ...fields, city: 'Swat', fuel: 'petrol', transmission: 'manual', engineCc: 1300, ncp: true }, prediction: { confidence: 'HIGH', known_model: true, comparable_count: 100 }, anomaly: { reasons: [] } };
  assert.strictEqual(buildFlags(base).some((f) => /NCP/.test(f.code)), false);
});
test('Roman Pashto draft is kept when it passes the checks and dropped when it does not', () => {
  const allowed = new Set([4300000, 3900000, 2018, 60000]);
  const en = 'Hello, I am interested in the 2018 Corolla listed at PKR 4,300,000. Could you answer a few questions please.';
  const ru = 'Assalam o Alaikum. Mujhe aap ki 2018 Corolla (PKR 4,300,000) mein dilchaspi hai. Kuch sawalon ke jawab dein.';
  const ps = 'Salam. Zaya ta 2018 Corolla (PKR 4,300,000) khwakha da. Mehrbani wakra pa dey bab ke kuch pukhtane wakra.';
  assert.strictEqual(validateDrafts({ en, romanUrdu: ru, romanPashto: ps }, allowed).romanPashto, ps);
  assert.strictEqual(validateDrafts({ en, romanUrdu: ru, romanPashto: 'Dalta 9999999 rupay dey. xxxxxxxxxxxxxxxxxxxxx' }, allowed).romanPashto, undefined);
  assert.strictEqual(validateDrafts({ en, romanUrdu: ru }, allowed).romanPashto, undefined);
});

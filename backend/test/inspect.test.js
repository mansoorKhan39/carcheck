const test = require('node:test');
const assert = require('node:assert');
const { inspectPhoto, normalizeBox } = require('../src/services/inspect');
const { SHOT_BY_ID, EXTRA_SHOT } = require('../src/rules/shots');

const fields = { make: 'toyota', model: 'corolla', year: 2018, mileage: 60000, price: 4300000 };
const say = (obj) => ({ vision: async () => ({ text: JSON.stringify(obj) }) });
const run = (obj, shotId = 'engine') => inspectPhoto({ llm: say(obj), fields, shot: shotId === 'extra' ? EXTRA_SHOT : SHOT_BY_ID[shotId], imageBase64: 'x'.repeat(200), mime: 'image/jpeg' });

test('a clear photo of the right part passes, issues get boxes as fractions', async () => {
  const r = await run({
    isPersonalDocument: false, part: 'engine', quality: 'GOOD', message: 'Possible oil near the valve cover.', confidence: 'medium',
    issues: [{ label: 'oil_leak', severity: 'medium', confidence: 'high', box_2d: [200, 100, 400, 300] }],
  });
  assert.strictEqual(r.quality, 'GOOD');
  assert.strictEqual(r.status, 'ISSUE');
  assert.deepStrictEqual(r.issues[0].box, { x: 0.1, y: 0.2, w: 0.2, h: 0.2 });
  assert.strictEqual(r.issues[0].severity, 'MEDIUM');
});
test('no problems visible gives OK (never "good")', async () => {
  const r = await run({ isPersonalDocument: false, part: 'engine', quality: 'GOOD', message: '', confidence: 'HIGH', issues: [] });
  assert.strictEqual(r.status, 'OK');
  assert.match(r.message, /Nothing wrong is visible/);
});
test('the wrong part means retake, with an instruction', async () => {
  const r = await run({ isPersonalDocument: false, part: 'tyre', quality: 'GOOD', message: 'A tyre.', issues: [{ label: 'tyre_wear', severity: 'LOW', box_2d: null }] }, 'engine');
  assert.strictEqual(r.quality, 'RETAKE');
  assert.match(r.retakeReason, /looks like a tyre/);
  assert.match(r.retakeReason, /Open the bonnet/);
  assert.deepStrictEqual(r.issues, []);
  assert.strictEqual(r.status, 'UNCLEAR');
});
test('left and front count as the same family (outside of the car); an unclear photo asks for a retake', async () => {
  const ok = await run({ isPersonalDocument: false, part: 'front', quality: 'GOOD', message: 'Clear.', issues: [] }, 'left');
  assert.strictEqual(ok.quality, 'GOOD');
  const dark = await run({ isPersonalDocument: false, part: 'engine', quality: 'RETAKE', retakeReason: 'It is too dark. Use daylight.', issues: [{ label: 'rust', severity: 'HIGH' }] });
  assert.strictEqual(dark.quality, 'RETAKE');
  assert.strictEqual(dark.message, 'It is too dark. Use daylight.');
  assert.deepStrictEqual(dark.issues, []);
});
test('odometer reading that differs from the listing is a HIGH issue', async () => {
  const r = await run({ isPersonalDocument: false, part: 'odometer', quality: 'GOOD', message: 'Odometer is readable.', odometerKm: 118500, issues: [] }, 'odometer');
  assert.strictEqual(r.odometerKm, 118500);
  assert.ok(r.issues.some((i) => i.label === 'odometer_mismatch' && i.severity === 'HIGH'));
  assert.match(r.message, /118,500 km but the listing says 60,000 km/);
  const close = await run({ isPersonalDocument: false, part: 'odometer', quality: 'GOOD', message: 'Readable.', odometerKm: 60500, issues: [] }, 'odometer');
  assert.strictEqual(close.issues.length, 0);
});
test('personal documents are rejected, "safe" claims removed, bad boxes dropped, bad JSON and missing AI handled', async () => {
  await assert.rejects(run({ isPersonalDocument: true }), (e) => e.code === 'PERSONAL_DOCUMENT' && e.status === 422);
  const r = await run({ isPersonalDocument: false, part: 'engine', quality: 'GOOD', message: 'The engine is safe to buy. Dust is visible.', issues: [
    { label: 'rust', severity: 'LOW', box_2d: [1, 1, 3, 3] }, { label: 'ufo', severity: 'zzz', box_2d: [500, 500, 700, 700] } ] });
  assert.doesNotMatch(r.message, /safe to buy/);
  assert.strictEqual(r.issues[0].box, undefined);
  assert.strictEqual(r.issues[1].label, 'other');
  assert.strictEqual(r.issues[1].severity, 'LOW');
  await assert.rejects(inspectPhoto({ llm: { vision: async () => ({ text: 'sorry' }) }, fields, shot: SHOT_BY_ID.engine, imageBase64: 'x', mime: 'image/jpeg' }), (e) => e.code === 'PHOTO_FAILED');
  await assert.rejects(inspectPhoto({ llm: null, fields, shot: SHOT_BY_ID.engine, imageBase64: 'x', mime: 'image/jpeg' }), (e) => e.code === 'AI_NOT_CONFIGURED');
  assert.strictEqual(normalizeBox([0, 0, 1000, 1000]), null);
});
test('extra photos accept any part', async () => {
  const r = await run({ isPersonalDocument: false, part: 'boot', quality: 'GOOD', message: 'Boot floor is clear.', issues: [] }, 'extra');
  assert.strictEqual(r.quality, 'GOOD');
});

test('video: several frames go to the AI in one call, no boxes are kept, a wrong or unclear clip asks for a retake', async () => {
  const frames = [1, 2, 3].map(() => ({ mime: 'image/jpeg', image: 'x'.repeat(200) }));
  let seen;
  const llm = { vision: async (req) => { seen = req; return { text: JSON.stringify({ isPersonalDocument: false, part: 'other', quality: 'GOOD', message: 'No smoke is visible in the frames.', confidence: 'medium', issues: [{ label: 'oil_leak', severity: 'LOW', box_2d: [100, 100, 300, 300] }] }) }; } };
  const shot = SHOT_BY_ID.video_coldstart;
  const r = await inspectPhoto({ llm, fields, shot, frames });
  assert.strictEqual(seen.images.length, 3);
  assert.match(seen.system, /Sound is NOT analysed/);
  assert.strictEqual(r.quality, 'GOOD');
  assert.strictEqual(r.issues[0].box, undefined);
  assert.strictEqual(r.status, 'ISSUE');
  const bad = await inspectPhoto({ llm: say({ isPersonalDocument: false, part: 'other', quality: 'RETAKE', retakeReason: 'The engine is not in the frames. Open the bonnet and film the engine.' }), fields, shot, frames });
  assert.strictEqual(bad.quality, 'RETAKE');
  await assert.rejects(inspectPhoto({ llm: say({ isPersonalDocument: true }), fields, shot, frames }), (e) => e.code === 'PERSONAL_DOCUMENT');
});

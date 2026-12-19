const test = require('node:test');
const assert = require('node:assert');
const { analyzePhoto } = require('../src/services/photoCheck');

const fields = { make: 'toyota', model: 'corolla', year: 2018, mileage: 60000 };
const llmSaying = (obj) => ({ vision: async () => ({ text: typeof obj === 'string' ? obj : JSON.stringify(obj) }) });
const run = (llm, type = 'tyres') => analyzePhoto({ llm, fields, type, imageBase64: 'x'.repeat(200), mime: 'image/jpeg' });

test('normal photo gives a finding with confidence', async () => {
  const f = await run(llmSaying({ isPersonalDocument: false, usable: true, finding: 'Rear tyres look worn on the inner edge.', confidence: 'medium' }));
  assert.deepStrictEqual(f, { type: 'tyres', text: 'Rear tyres look worn on the inner edge.', confidence: 'MEDIUM', status: 'UNCLEAR' });
});
test('personal document is rejected and nothing is returned', async () => {
  await assert.rejects(run(llmSaying({ isPersonalDocument: true, finding: '' })), (e) => e.code === 'PERSONAL_DOCUMENT' && e.status === 422);
  await assert.rejects(run(llmSaying({ isPersonalDocument: 'true' })), (e) => e.code === 'PERSONAL_DOCUMENT');
});
test('"safe" claims are removed from the finding', async () => {
  const f = await run(llmSaying({ isPersonalDocument: false, usable: true, finding: 'The engine bay is safe to buy. Some oil is visible near the cap.', confidence: 'HIGH' }));
  assert.doesNotMatch(f.text, /safe to buy/);
  assert.match(f.text, /oil is visible/);
});
test('unclear photo becomes LOW confidence and says it cannot tell', async () => {
  const f = await run(llmSaying({ isPersonalDocument: false, usable: false, finding: '', confidence: 'HIGH' }));
  assert.strictEqual(f.confidence, 'LOW');
  assert.match(f.text, /cannot tell/i);
});
test('bad confidence value falls back to LOW', async () => {
  const f = await run(llmSaying({ isPersonalDocument: false, usable: true, finding: 'Dashboard shows no warning lights.', confidence: 'certain' }));
  assert.strictEqual(f.confidence, 'LOW');
});
test('non-JSON answer from the AI gives PHOTO_FAILED', async () => {
  await assert.rejects(run(llmSaying('sorry, no')), (e) => e.code === 'PHOTO_FAILED');
});
test('no AI or no vision support gives AI_NOT_CONFIGURED; bad type is rejected', async () => {
  await assert.rejects(run(null), (e) => e.code === 'AI_NOT_CONFIGURED');
  await assert.rejects(run({ chat: async () => ({}) }), (e) => e.code === 'AI_NOT_CONFIGURED');
  await assert.rejects(run(llmSaying({}), 'video'), (e) => e.code === 'VALIDATION_ERROR');
});
test('the prompt carries the listing and photo type, and the system prompt forbids "safe" claims', async () => {
  let seen;
  const llm = { vision: async (req) => { seen = req; return { text: '{"isPersonalDocument":false,"usable":true,"finding":"ok","confidence":"LOW"}' }; } };
  await run(llm, 'dashboard');
  assert.match(seen.prompt, /2018 toyota corolla/);
  assert.match(seen.prompt, /dashboard/);
  assert.match(seen.system, /Never say the car is safe/);
});

test('gemini and groq vision send the image in their own format', async () => {
  const { createGemini } = require('../src/llm/gemini');
  const { createGroq } = require('../src/llm/groq');
  let gBody, qBody;
  const gem = createGemini({ apiKey: 'k', model: 'm', fetchImpl: async (u, o) => { gBody = JSON.parse(o.body); return { ok: true, json: async () => ({ candidates: [{ content: { parts: [{ text: '{"a":1}' }] } }] }) }; } });
  const grq = createGroq({ apiKey: 'k', model: 'm', fetchImpl: async (u, o) => { qBody = JSON.parse(o.body); return { ok: true, json: async () => ({ choices: [{ message: { content: '{"a":2}' } }] }) }; } });
  assert.strictEqual((await gem.vision({ system: 's', prompt: 'p', imageBase64: 'QUJD', mime: 'image/png' })).text, '{"a":1}');
  assert.strictEqual((await grq.vision({ system: 's', prompt: 'p', imageBase64: 'QUJD', mime: 'image/png' })).text, '{"a":2}');
  assert.strictEqual(gBody.contents[0].parts[1].inlineData.data, 'QUJD');
  assert.strictEqual(qBody.messages[1].content[1].image_url.url, 'data:image/png;base64,QUJD');
});

test('chat prompt includes photo findings so the assistant can use them', () => {
  const { chatSystemPrompt } = require('../src/agent/prompt');
  const p = chatSystemPrompt({ fields: {}, flags: [], findings: [{ type: 'tyres', text: 'Uneven wear.', confidence: 'LOW' }] });
  assert.match(p, /Uneven wear\./);
});

test('video frames: several images go to the AI in one call and the result is a finding', async () => {
  const { analyzeFrames } = require('../src/services/photoCheck');
  let seen;
  const llm = { vision: async (req) => { seen = req; return { text: '{"isPersonalDocument":false,"usable":true,"finding":"No smoke is visible in the frames.","confidence":"medium"}' }; } };
  const frames = [1, 2, 3].map(() => ({ mime: 'image/jpeg', image: 'x'.repeat(200) }));
  const f = await analyzeFrames({ llm, fields, type: 'video_cold_start', frames });
  assert.deepStrictEqual(f, { type: 'video_cold_start', text: 'No smoke is visible in the frames.', confidence: 'MEDIUM', status: 'UNCLEAR' });
  assert.strictEqual(seen.images.length, 3);
  assert.match(seen.system, /Sound is NOT analysed/);
});
test('video frames: personal document, bad type and missing AI are handled', async () => {
  const { analyzeFrames } = require('../src/services/photoCheck');
  const frames = [{ mime: 'image/jpeg', image: 'x'.repeat(200) }, { mime: 'image/jpeg', image: 'x'.repeat(200) }];
  await assert.rejects(analyzeFrames({ llm: llmSaying({ isPersonalDocument: true }), fields, type: 'video_walkaround', frames }), (e) => e.code === 'PERSONAL_DOCUMENT');
  await assert.rejects(analyzeFrames({ llm: llmSaying({}), fields, type: 'tyres', frames }), (e) => e.code === 'VALIDATION_ERROR');
  await assert.rejects(analyzeFrames({ llm: null, fields, type: 'video_walkaround', frames }), (e) => e.code === 'AI_NOT_CONFIGURED');
});
test('adapters send every frame', async () => {
  const { createGemini } = require('../src/llm/gemini');
  const { createGroq } = require('../src/llm/groq');
  let g, q;
  const gem = createGemini({ apiKey: 'k', model: 'm', fetchImpl: async (u, o) => { g = JSON.parse(o.body); return { ok: true, json: async () => ({ candidates: [{ content: { parts: [{ text: '{}' }] } }] }) }; } });
  const grq = createGroq({ apiKey: 'k', model: 'm', fetchImpl: async (u, o) => { q = JSON.parse(o.body); return { ok: true, json: async () => ({ choices: [{ message: { content: '{}' } }] }) }; } });
  const images = [{ imageBase64: 'QQ==', mime: 'image/jpeg' }, { imageBase64: 'Qg==', mime: 'image/jpeg' }];
  await gem.vision({ system: 's', prompt: 'p', images });
  await grq.vision({ system: 's', prompt: 'p', images });
  assert.strictEqual(g.contents[0].parts.length, 3);
  assert.strictEqual(q.messages[1].content.length, 3);
});

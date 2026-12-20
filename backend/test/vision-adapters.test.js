const test = require('node:test');
const assert = require('node:assert');

test('gemini and groq send the image in their own format', async () => {
  const { createGemini } = require('../src/llm/gemini');
  const { createGroq } = require('../src/llm/groq');
  let g, q;
  const gem = createGemini({ apiKey: 'k', model: 'm', fetchImpl: async (u, o) => { g = JSON.parse(o.body); return { ok: true, json: async () => ({ candidates: [{ content: { parts: [{ text: '{"a":1}' }] } }] }) }; } });
  const grq = createGroq({ apiKey: 'k', model: 'm', fetchImpl: async (u, o) => { q = JSON.parse(o.body); return { ok: true, json: async () => ({ choices: [{ message: { content: '{"a":2}' } }] }) }; } });
  assert.strictEqual((await gem.vision({ system: 's', prompt: 'p', imageBase64: 'QUJD', mime: 'image/png' })).text, '{"a":1}');
  assert.strictEqual((await grq.vision({ system: 's', prompt: 'p', imageBase64: 'QUJD', mime: 'image/png' })).text, '{"a":2}');
  assert.strictEqual(g.contents[0].parts[1].inlineData.data, 'QUJD');
  assert.strictEqual(q.messages[1].content[1].image_url.url, 'data:image/png;base64,QUJD');
});
test('chat prompt carries photo findings and the condition price, in English only', () => {
  const { chatSystemPrompt } = require('../src/agent/prompt');
  const p = chatSystemPrompt({ fields: {}, flags: [], findings: [{ type: 'tyre_fl', text: 'Uneven wear.', confidence: 'LOW', quality: 'GOOD' }], condition: { gradeText: 'Fair', band: { low: 1, high: 2 } } });
  assert.match(p, /Uneven wear\./);
  assert.match(p, /priceForConditionPKR/);
  assert.doesNotMatch(p, /Roman/);
});

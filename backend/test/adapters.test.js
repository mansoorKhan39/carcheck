const test = require('node:test');
const assert = require('node:assert');
const { createGroq, toMessages } = require('../src/llm/groq');
const { createGemini, toContents, toGeminiSchema } = require('../src/llm/gemini');
const { getLLM } = require('../src/llm');

const reply = (data, status = 200) => ({ ok: status < 300, status, json: async () => data });
const noSleep = async () => {};
const TOOLS = [{ name: 'predict_fair_price', description: 'd', parameters: { type: 'object', properties: {} } }];

const conversation = [
  { role: 'user', text: 'analyse' },
  { role: 'assistant', text: '', toolCalls: [{ id: 'c1', name: 'a', args: { x: 1 } }, { id: 'c2', name: 'b', args: {} }], raw: null },
  { role: 'tool', toolCallId: 'c1', name: 'a', content: '{"ok":true}' },
  { role: 'tool', toolCallId: 'c2', name: 'b', content: '{"n":2}' },
];

// ---------- Groq (OpenAI-compatible) ----------
test('groq: request shape, tool-call conversion and response parsing', async () => {
  let seen;
  const fetchImpl = async (url, opts) => {
    seen = { url, opts, body: JSON.parse(opts.body) };
    return reply({ choices: [{ message: { content: null, tool_calls: [{ id: 't1', function: { name: 'predict_fair_price', arguments: '{"a":1}' } }] } }] });
  };
  const llm = createGroq({ apiKey: 'K', model: 'm1', fetchImpl, sleep: noSleep });
  const out = await llm.chat({ system: 'SYS', messages: conversation, tools: TOOLS });
  assert.strictEqual(seen.url, 'https://api.groq.com/openai/v1/chat/completions');
  assert.strictEqual(seen.opts.headers.Authorization, 'Bearer K');
  assert.strictEqual(seen.body.model, 'm1');
  assert.strictEqual(seen.body.tools[0].type, 'function');
  assert.strictEqual(seen.body.tool_choice, 'auto');
  assert.strictEqual(seen.body.response_format, undefined);
  const m = seen.body.messages;
  assert.deepStrictEqual(m[0], { role: 'system', content: 'SYS' });
  assert.strictEqual(m[2].tool_calls[0].function.arguments, '{"x":1}');
  assert.deepStrictEqual(m[3], { role: 'tool', tool_call_id: 'c1', content: '{"ok":true}' });
  assert.deepStrictEqual(out.toolCalls, [{ id: 't1', name: 'predict_fair_price', args: { a: 1 } }]);
});

test('groq: json mode adds response_format only when there are no tools', async () => {
  let body;
  const llm = createGroq({ apiKey: 'K', model: 'm', sleep: noSleep,
    fetchImpl: async (u, o) => { body = JSON.parse(o.body); return reply({ choices: [{ message: { content: '{"a":1}' } }] }); } });
  const out = await llm.chat({ system: 's', messages: [{ role: 'user', text: 'x' }], json: true });
  assert.deepStrictEqual(body.response_format, { type: 'json_object' });
  assert.strictEqual(out.text, '{"a":1}');
});

test('groq: bad tool-call arguments become {} instead of crashing', async () => {
  const llm = createGroq({ apiKey: 'K', model: 'm', sleep: noSleep,
    fetchImpl: async () => reply({ choices: [{ message: { tool_calls: [{ id: '1', function: { name: 'x', arguments: '{oops' } }] } }] }) });
  const out = await llm.chat({ system: 's', messages: [{ role: 'user', text: 'x' }], tools: TOOLS });
  assert.deepStrictEqual(out.toolCalls[0].args, {});
});

test('groq: error mapping and one retry', async () => {
  const ok = reply({ choices: [{ message: { content: 'hi' } }] });
  const mk = (...responses) => { const q = [...responses]; return createGroq({ apiKey: 'K', model: 'm', sleep: noSleep,
    fetchImpl: async () => { const r = q.shift(); if (r instanceof Error) throw r; return r; } }); };
  const msgs = [{ role: 'user', text: 'x' }];
  assert.strictEqual((await mk(reply({}, 429), ok).chat({ system: 's', messages: msgs })).text, 'hi');
  await assert.rejects(mk(reply({}, 401)).chat({ system: 's', messages: msgs }), (e) => e.code === 'AI_NOT_CONFIGURED');
  await assert.rejects(mk(reply({}, 500), reply({}, 500)).chat({ system: 's', messages: msgs }), (e) => e.code === 'AI_UNAVAILABLE' && e.status === 503);
  await assert.rejects(mk(new Error('net'), new Error('net')).chat({ system: 's', messages: msgs }), (e) => e.code === 'AI_UNAVAILABLE');
  await assert.rejects(mk(reply({ choices: [] })).chat({ system: 's', messages: msgs }), (e) => e.code === 'AI_UNAVAILABLE');
});

// ---------- Gemini ----------
test('gemini: request shape; no-argument tools have no parameters; header and URL', async () => {
  let seen;
  const fetchImpl = async (url, opts) => { seen = { url, opts, body: JSON.parse(opts.body) }; return reply({ candidates: [{ content: { role: 'model', parts: [{ text: 'hello' }] } }] }); };
  const llm = createGemini({ apiKey: 'G', model: 'gm-1', fetchImpl, sleep: noSleep });
  const out = await llm.chat({ system: 'SYS', messages: [{ role: 'user', text: 'hi' }], tools: TOOLS });
  assert.match(seen.url, /generativelanguage\.googleapis\.com\/v1beta\/models\/gm-1:generateContent$/);
  assert.strictEqual(seen.opts.headers['x-goog-api-key'], 'G');
  assert.deepStrictEqual(seen.body.systemInstruction, { parts: [{ text: 'SYS' }] });
  assert.strictEqual(seen.body.tools[0].functionDeclarations[0].parameters, undefined);
  assert.strictEqual(out.text, 'hello');
});

test('gemini: schema is converted (upper-case types, no additionalProperties)', () => {
  const s = toGeminiSchema({ type: 'object', additionalProperties: false, properties: { a: { type: 'string' }, b: { type: 'array', items: { type: 'integer' } } }, required: ['a'] });
  assert.deepStrictEqual(s, { type: 'OBJECT', properties: { a: { type: 'STRING' }, b: { type: 'ARRAY', items: { type: 'INTEGER' } } }, required: ['a'] });
});

test('gemini: the model turn is sent back unchanged and tool results are grouped in one user turn', () => {
  const raw = { role: 'model', parts: [{ functionCall: { name: 'a', args: {} }, thoughtSignature: 'SIG' }] };
  const contents = toContents([
    { role: 'user', text: 'go' },
    { role: 'assistant', text: '', toolCalls: [{ id: 'a_0', name: 'a', args: {} }], raw },
    { role: 'tool', toolCallId: 'local:a_0', name: 'a', content: '{"ok":true}' },
    { role: 'tool', toolCallId: 'b_1', name: 'b', content: 'plain text' },
  ]);
  assert.strictEqual(contents.length, 3);
  assert.deepStrictEqual(contents[1], raw); // signature preserved
  assert.strictEqual(contents[2].role, 'user');
  assert.strictEqual(contents[2].parts.length, 2);
  assert.deepStrictEqual(contents[2].parts[0].functionResponse, { name: 'a', response: { ok: true } });
  assert.deepStrictEqual(contents[2].parts[1].functionResponse.response, { result: 'plain text' });
  // an id that came from Google is sent back, an id we made up is not
  assert.strictEqual(contents[2].parts[0].functionResponse.id, undefined);
  assert.strictEqual(contents[2].parts[1].functionResponse.id, 'b_1');
  assert.ok(!('__tool' in contents[2]));
});

test('gemini: function calls are parsed, thought parts are skipped, json mode sets mime type', async () => {
  let body;
  const llm = createGemini({ apiKey: 'G', model: 'm', sleep: noSleep, fetchImpl: async (u, o) => {
    body = JSON.parse(o.body);
    return reply({ candidates: [{ content: { role: 'model', parts: [{ text: 'thinking', thought: true }, { functionCall: { name: 'predict_fair_price', args: {} } }, { text: 'final' }] } }] });
  } });
  const out = await llm.chat({ system: 's', messages: [{ role: 'user', text: 'x' }], json: true });
  assert.strictEqual(body.generationConfig.responseMimeType, 'application/json');
  assert.strictEqual(out.text, 'final');
  assert.deepStrictEqual(out.toolCalls, [{ id: 'local:predict_fair_price_0', name: 'predict_fair_price', args: {} }]);
});

test('gemini: error mapping (no candidates, 401, 429 then ok)', async () => {
  const msgs = [{ role: 'user', text: 'x' }];
  const mk = (...rs) => { const q = [...rs]; return createGemini({ apiKey: 'G', model: 'm', sleep: noSleep, fetchImpl: async () => q.shift() }); };
  await assert.rejects(mk(reply({ candidates: [] })).chat({ system: 's', messages: msgs }), (e) => e.code === 'AI_UNAVAILABLE');
  await assert.rejects(mk(reply({}, 401)).chat({ system: 's', messages: msgs }), (e) => e.code === 'AI_NOT_CONFIGURED');
  const ok = reply({ candidates: [{ content: { role: 'model', parts: [{ text: 'ok' }] } }] });
  assert.strictEqual((await mk(reply({}, 429), ok).chat({ system: 's', messages: msgs })).text, 'ok');
});

// ---------- provider selection ----------
test('getLLM: empty provider = no AI; wrong config = AI_NOT_CONFIGURED; valid config = adapter', () => {
  assert.strictEqual(getLLM({}), null);
  assert.throws(() => getLLM({ LLM_PROVIDER: 'groq', GROQ_API_KEY: 'k' }), (e) => e.code === 'AI_NOT_CONFIGURED'); // no model
  assert.throws(() => getLLM({ LLM_PROVIDER: 'groq', LLM_MODEL: 'm' }), (e) => e.code === 'AI_NOT_CONFIGURED');  // no key
  assert.throws(() => getLLM({ LLM_PROVIDER: 'other', LLM_MODEL: 'm' }), (e) => e.code === 'AI_NOT_CONFIGURED');
  assert.strictEqual(getLLM({ LLM_PROVIDER: 'Groq', LLM_MODEL: 'm', GROQ_API_KEY: 'k' }).name, 'groq');
  assert.strictEqual(getLLM({ LLM_PROVIDER: 'gemini', LLM_MODEL: 'm', GEMINI_API_KEY: 'k' }).name, 'gemini');
});

test('groq toMessages: assistant without tool calls has no tool_calls key', () => {
  const m = toMessages('s', [{ role: 'assistant', text: 'hi' }]);
  assert.strictEqual('tool_calls' in m[1], false);
});

test('gemini: an id returned by Google is kept on the tool call', async () => {
  const llm = createGemini({ apiKey: 'G', model: 'm', sleep: noSleep, fetchImpl: async () =>
    reply({ candidates: [{ content: { role: 'model', parts: [{ functionCall: { id: 'abc123', name: 'predict_fair_price', args: {} } }] } }] }) });
  const out = await llm.chat({ system: 's', messages: [{ role: 'user', text: 'x' }], tools: TOOLS });
  assert.strictEqual(out.toolCalls[0].id, 'abc123');
});

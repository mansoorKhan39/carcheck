// Groq adapter. Groq uses the OpenAI-compatible chat completions format (checked in Groq docs, Dec 2026).
// Internal message format (same for every provider):
//   {role:'user', text} | {role:'assistant', text, toolCalls:[{id,name,args}], raw} | {role:'tool', toolCallId, name, content}
const { llmError } = require('./errors');

const ENDPOINT = 'https://api.groq.com/openai/v1/chat/completions';
const defaultSleep = (ms) => new Promise((r) => setTimeout(r, ms));

function safeArgs(s) {
  if (s && typeof s === 'object') return s;
  try { return s ? JSON.parse(s) : {}; } catch (e) { return {}; }
}

function toMessages(system, messages) {
  const out = [{ role: 'system', content: system }];
  for (const m of messages) {
    if (m.role === 'user') out.push({ role: 'user', content: m.text });
    else if (m.role === 'assistant') {
      const msg = { role: 'assistant', content: m.text || null };
      if (m.toolCalls && m.toolCalls.length) {
        msg.tool_calls = m.toolCalls.map((tc) => ({
          id: tc.id, type: 'function', function: { name: tc.name, arguments: JSON.stringify(tc.args || {}) },
        }));
      }
      out.push(msg);
    } else if (m.role === 'tool') {
      out.push({ role: 'tool', tool_call_id: m.toolCallId, content: m.content });
    }
  }
  return out;
}

function createGroq({ apiKey, model, fetchImpl = fetch, sleep = defaultSleep }) {
  async function post(body) {
    for (let attempt = 0; attempt < 2; attempt++) {
      let res;
      try {
        res = await fetchImpl(ENDPOINT, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${apiKey}` },
          body: JSON.stringify(body),
          signal: AbortSignal.timeout(45000),
        });
      } catch (e) {
        if (attempt === 0) { await sleep(1500); continue; }
        throw llmError();
      }
      if (res.ok) return res.json();
      if (res.status === 401 || res.status === 403) throw llmError('AI_NOT_CONFIGURED');
      if ((res.status === 429 || res.status >= 500) && attempt === 0) { await sleep(2000); continue; }
      throw llmError();
    }
    throw llmError();
  }

  async function chat({ system, messages, tools = [], temperature = 0.2, json = false }) {
    const body = { model, temperature, messages: toMessages(system, messages) };
    if (tools.length) {
      body.tools = tools.map((t) => ({
        type: 'function',
        function: { name: t.name, description: t.description, parameters: t.parameters || { type: 'object', properties: {} } },
      }));
      body.tool_choice = 'auto';
    } else if (json) {
      body.response_format = { type: 'json_object' }; // prompt must contain the word JSON
    }
    const data = await post(body);
    const msg = data && data.choices && data.choices[0] && data.choices[0].message;
    if (!msg) throw llmError();
    const toolCalls = (msg.tool_calls || []).map((tc) => ({
      id: tc.id, name: tc.function && tc.function.name, args: safeArgs(tc.function && tc.function.arguments),
    }));
    return { text: msg.content || '', toolCalls, raw: msg };
  }

  // One photo in, JSON text out. LLM_MODEL must be a vision-capable model for this to work.
  async function vision({ system, prompt, imageBase64, mime, images, temperature = 0.1 }) {
    const imgs = images || [{ imageBase64, mime }];
    const data = await post({
      model, temperature, response_format: { type: 'json_object' },
      messages: [
        { role: 'system', content: system },
        { role: 'user', content: [
          { type: 'text', text: prompt },
          ...imgs.map((i) => ({ type: 'image_url', image_url: { url: `data:${i.mime};base64,${i.imageBase64}` } })),
        ] },
      ],
    });
    const msg = data && data.choices && data.choices[0] && data.choices[0].message;
    if (!msg) throw llmError();
    return { text: msg.content || '' };
  }

  return { name: 'groq', chat, vision };
}

module.exports = { createGroq, toMessages };

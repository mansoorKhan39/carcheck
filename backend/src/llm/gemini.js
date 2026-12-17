// Gemini adapter (Google AI Studio REST). Function-calling shape (functionDeclarations / functionCall /
// functionResponse) is from Google docs. The AI Studio URL and x-goog-api-key header are from my own knowledge:
// verify with one real call.
// Important: the model turn is stored raw and sent back unchanged, because Google says opaque
// "thought signatures" must be returned in the next turn for multi-step tool use.
const { llmError } = require('./errors');

const base = (model) => `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`;
const defaultSleep = (ms) => new Promise((r) => setTimeout(r, ms));

// Gemini uses an OpenAPI-style schema: upper-case types, no additionalProperties.
function toGeminiSchema(s) {
  if (Array.isArray(s)) return s.map(toGeminiSchema);
  if (!s || typeof s !== 'object') return s;
  const out = {};
  for (const [k, v] of Object.entries(s)) {
    if (k === 'additionalProperties' || k === '$schema') continue;
    if (k === 'type' && typeof v === 'string') out.type = v.toUpperCase();
    else if (k === 'properties') out.properties = Object.fromEntries(Object.entries(v).map(([pk, pv]) => [pk, toGeminiSchema(pv)]));
    else out[k] = toGeminiSchema(v);
  }
  return out;
}

function asObject(content) {
  try {
    const v = JSON.parse(content);
    return v && typeof v === 'object' && !Array.isArray(v) ? v : { result: v };
  } catch (e) { return { result: content }; }
}

function toContents(messages) {
  const out = [];
  for (const m of messages) {
    if (m.role === 'user') out.push({ role: 'user', parts: [{ text: m.text }] });
    else if (m.role === 'assistant') {
      if (m.raw && Array.isArray(m.raw.parts)) out.push(m.raw); // echo verbatim
      else {
        const parts = [];
        if (m.text) parts.push({ text: m.text });
        for (const tc of m.toolCalls || []) parts.push({ functionCall: { name: tc.name, args: tc.args || {} } });
        out.push({ role: 'model', parts });
      }
    } else if (m.role === 'tool') {
      const part = { functionResponse: { name: m.name, response: asObject(m.content) } };
      // Google's docs return an id with each functionCall and expect it back. Ids we made up ("local:...") are not sent.
      if (m.toolCallId && !String(m.toolCallId).startsWith('local:')) part.functionResponse.id = m.toolCallId;
      const last = out[out.length - 1];
      if (last && last.__tool) last.parts.push(part); // several tool results go in ONE user turn
      else out.push({ role: 'user', parts: [part], __tool: true });
    }
  }
  return out.map((c) => { const { __tool, ...rest } = c; return rest; });
}

function createGemini({ apiKey, model, fetchImpl = fetch, sleep = defaultSleep }) {
  async function post(body) {
    for (let attempt = 0; attempt < 2; attempt++) {
      let res;
      try {
        res = await fetchImpl(base(model), {
          method: 'POST',
          headers: { 'Content-Type': 'application/json', 'x-goog-api-key': apiKey },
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
    const body = {
      systemInstruction: { parts: [{ text: system }] },
      contents: toContents(messages),
      generationConfig: { temperature },
    };
    if (tools.length) {
      body.tools = [{
        functionDeclarations: tools.map((t) => {
          const d = { name: t.name, description: t.description };
          const hasParams = t.parameters && t.parameters.properties && Object.keys(t.parameters.properties).length;
          if (hasParams) d.parameters = toGeminiSchema(t.parameters); // omit for no-argument tools
          return d;
        }),
      }];
    } else if (json) {
      body.generationConfig.responseMimeType = 'application/json';
    }
    const data = await post(body);
    const content = data && data.candidates && data.candidates[0] && data.candidates[0].content;
    if (!content || !Array.isArray(content.parts)) throw llmError();
    const text = content.parts.filter((p) => typeof p.text === 'string' && !p.thought).map((p) => p.text).join('');
    const toolCalls = content.parts.filter((p) => p.functionCall).map((p, i) => ({
      id: p.functionCall.id || `local:${p.functionCall.name}_${i}`, name: p.functionCall.name, args: p.functionCall.args || {},
    }));
    return { text, toolCalls, raw: content };
  }

  // One photo in, JSON text out. The image is only sent to the AI, never stored by us.
  async function vision({ system, prompt, imageBase64, mime, images, temperature = 0.1 }) {
    const imgs = images || [{ imageBase64, mime }];
    const data = await post({
      systemInstruction: { parts: [{ text: system }] },
      contents: [{ role: 'user', parts: [{ text: prompt }, ...imgs.map((i) => ({ inlineData: { mimeType: i.mime, data: i.imageBase64 } }))] }],
      generationConfig: { temperature, responseMimeType: 'application/json' },
    });
    const parts = data && data.candidates && data.candidates[0] && data.candidates[0].content && data.candidates[0].content.parts;
    if (!Array.isArray(parts)) throw llmError();
    return { text: parts.filter((x) => typeof x.text === 'string' && !x.thought).map((x) => x.text).join('') };
  }

  return { name: 'gemini', chat, vision };
}

module.exports = { createGemini, toContents, toGeminiSchema };

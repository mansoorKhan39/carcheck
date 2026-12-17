const { createGroq } = require('./groq');
const { createGemini } = require('./gemini');
const { llmError } = require('./errors');

// LLM_PROVIDER empty  -> returns null (no AI: the app still gives price, flags, verdict, checklist, templates)
// LLM_PROVIDER=groq|gemini -> needs LLM_MODEL and the matching API key
function getLLM(env = process.env) {
  const provider = (env.LLM_PROVIDER || '').trim().toLowerCase();
  if (!provider) return null;
  const model = (env.LLM_MODEL || '').trim();
  if (!model) throw llmError('AI_NOT_CONFIGURED');
  if (provider === 'groq' && env.GROQ_API_KEY) return createGroq({ apiKey: env.GROQ_API_KEY, model });
  if (provider === 'gemini' && env.GEMINI_API_KEY) return createGemini({ apiKey: env.GEMINI_API_KEY, model });
  throw llmError('AI_NOT_CONFIGURED');
}

module.exports = { getLLM };

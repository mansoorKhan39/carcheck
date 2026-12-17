// Codes the Flutter app can show: AI_UNAVAILABLE (provider down / rate limited), AI_NOT_CONFIGURED (missing key/model).
const llmError = (code = 'AI_UNAVAILABLE', status = 503) => Object.assign(new Error(code), { code, status });
module.exports = { llmError };

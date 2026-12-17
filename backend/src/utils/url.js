// FR-12: a pasted link is never fetched. If the text is only a link we ask for the text or a screenshot.
const isOnlyUrl = (text) => /^\s*https?:\/\/\S+\s*$/i.test(String(text || ''));
module.exports = { isOnlyUrl };

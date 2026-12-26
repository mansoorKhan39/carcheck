const { z } = require('zod');
const { getLLM } = require('../llm');
const { llmError } = require('../llm/errors');
const { registry } = require('../agent');
const { isOnlyUrl } = require('../utils/url');
const { conditionLines } = require('../utils/conditionLines');

// POST /listings/parse: text -> extracted fields. Does NOT use a quota check: the user reviews and
// corrects the fields (FR-14) before the real analysis starts.
exports.parse = async (req, res) => {
  const { text } = z.object({ text: z.string().trim().min(10).max(4000) }).parse(req.body);
  if (isOnlyUrl(text)) {
    return res.status(400).json({
      error: 'LINK_NOT_FETCHED',
      message: 'We do not open links. Please paste the listing text or upload a screenshot.',
    });
  }
  const llm = getLLM();
  if (!llm) throw llmError('AI_NOT_CONFIGURED');
  const result = await registry.get('parse_listing').run({ llm }, { text });
  res.json({ ...result, condition: conditionLines(text) });
};

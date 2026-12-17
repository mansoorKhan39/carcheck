const mongoose = require('mongoose');
const { z } = require('zod');
const Report = require('../models/Report');
const ChatMessage = require('../models/ChatMessage');
const { getLLM } = require('../llm');
const { llmError } = require('../llm/errors');
const { answerChat } = require('../agent/chat');

async function loadOwned(req) {
  if (!mongoose.isValidObjectId(req.params.id)) return null;
  return Report.findOne({ _id: req.params.id, userId: req.user._id }); // NFR-13
}

// FR-51: history comes back when the user reopens the report
exports.history = async (req, res) => {
  const r = await loadOwned(req);
  if (!r) return res.status(404).json({ error: 'NOT_FOUND' });
  const messages = await ChatMessage.find({ reportId: r._id }).sort({ createdAt: 1 }).limit(200).select('role text createdAt').lean();
  res.json({ messages });
};

// FR-50
exports.send = async (req, res) => {
  const r = await loadOwned(req);
  if (!r) return res.status(404).json({ error: 'NOT_FOUND' });
  if (r.status !== 'DONE') return res.status(409).json({ error: 'REPORT_NOT_READY' });
  const { message } = z.object({ message: z.string().trim().min(1).max(1000) }).parse(req.body);
  const llm = getLLM();
  if (!llm) throw llmError('AI_NOT_CONFIGURED');

  const recent = await ChatMessage.find({ reportId: r._id }).sort({ createdAt: -1 }).limit(10).lean();
  const history = recent.reverse();
  const { reply } = await answerChat({ llm, report: r.toObject(), history, message });
  // saved only after a successful answer, so history always alternates user/assistant
  await ChatMessage.create({ reportId: r._id, role: 'user', text: message });
  await ChatMessage.create({ reportId: r._id, role: 'assistant', text: reply });
  res.json({ reply });
};

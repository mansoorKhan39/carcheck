const mongoose = require('mongoose');
const { z } = require('zod');
const Report = require('../models/Report');
const AgentTrace = require('../models/AgentTrace');
const Feedback = require('../models/Feedback');
const { runPipeline } = require('../services/reportPipeline');
const { deleteReportData } = require('../services/cleanup');
const { buildOwnerPoints } = require('../rules/ownerPoints');

const optionalText = z.string().trim().max(60).optional();
const createSchema = z.object({
  make: z.string().trim().min(1).max(40),
  model: z.string().trim().min(1).max(60),
  year: z.number().int().min(1990).max(2027),
  mileage: z.number().int().min(0).max(1_000_000),
  price: z.number().int().positive().max(100_000_000),
  city: optionalText, fuel: optionalText, transmission: optionalText,
  engineCc: z.number().int().min(600).max(6000).optional(),
});

const dto = (r) => {
  const o = r.toObject ? r.toObject() : r;
  delete o.userId; delete o.__v;
  return o;
};

// The detail view also carries the plain-English points for talking to the owner.
const fullDto = (r) => {
  const o = dto(r);
  o.ownerPoints = buildOwnerPoints(o);
  return o;
};

// NFR-13: a user can only open their own reports (others get 404, not 403).
async function loadOwned(req) {
  const { id } = req.params;
  if (!mongoose.isValidObjectId(id)) return null;
  return Report.findOne({ _id: id, userId: req.user._id });
}

exports.create = async (req, res) => {
  const fields = createSchema.parse(req.body);
  // No monthly limit: everybody can check as many cars as they want.
  let report;
  try {
    report = await Report.create({ userId: req.user._id, status: 'PROCESSING', fields });
    await runPipeline(report);
    res.status(201).json(fullDto(report));
  } catch (e) {
    if (report) await Report.updateOne({ _id: report._id }, { status: 'FAILED', errorCode: e.code || 'SERVER_ERROR' });
    throw e;
  }
};

exports.list = async (req, res) => {
  const reports = await Report.find({ userId: req.user._id })
    .select('fields verdict priceRange confidence status createdAt')
    .sort({ createdAt: -1 }).limit(50).lean();
  res.json({ reports });
};

exports.get = async (req, res) => {
  const r = await loadOwned(req);
  if (!r) return res.status(404).json({ error: 'NOT_FOUND' });
  res.json(fullDto(r));
};

exports.trace = async (req, res) => {
  const r = await loadOwned(req);
  if (!r) return res.status(404).json({ error: 'NOT_FOUND' });
  const steps = await AgentTrace.find({ reportId: r._id }).sort({ createdAt: 1 }).select('tool summary durationMs createdAt').lean();
  res.json({ steps });
};

exports.remove = async (req, res) => {
  const r = await loadOwned(req);
  if (!r) return res.status(404).json({ error: 'NOT_FOUND' });
  await deleteReportData([r._id]);
  await r.deleteOne();
  res.json({ deleted: true });
};

exports.feedback = async (req, res) => {
  const r = await loadOwned(req);
  if (!r) return res.status(404).json({ error: 'NOT_FOUND' });
  const body = z.object({ correct: z.boolean(), note: z.string().trim().max(500).optional() }).parse(req.body);
  await Feedback.findOneAndUpdate(
    { reportId: r._id, userId: req.user._id }, body, { upsert: true, new: true }
  );
  res.json({ saved: true });
};

// FR-38: tick / untick one checklist item and keep it
exports.tick = async (req, res) => {
  const r = await loadOwned(req);
  if (!r) return res.status(404).json({ error: 'NOT_FOUND' });
  const { index, done } = z.object({ index: z.number().int().min(0), done: z.boolean() }).parse(req.body);
  if (index >= r.checklist.length) return res.status(400).json({ error: 'VALIDATION_ERROR' });
  r.checklist[index].done = done;
  await r.save();
  res.json({ saved: true });
};

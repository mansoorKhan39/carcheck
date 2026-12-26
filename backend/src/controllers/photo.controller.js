const mongoose = require('mongoose');
const { z } = require('zod');
const Report = require('../models/Report');
const { getLLM } = require('../llm');
const { llmError } = require('../llm/errors');
const { inspectPhoto } = require('../services/inspect');
const { SHOT_BY_ID, EXTRA_SHOT, MAX_PHOTOS } = require('../rules/shots');
const { computeCondition } = require('../rules/condition');
const { describeIssues, mergeIssues } = require('../services/describe');
const { computeNegotiation } = require('../rules/negotiation');

// ~900k base64 characters is about 650 KB of image. The app shrinks photos before sending.
const mimeSchema = z.enum(['image/jpeg', 'image/png', 'image/webp']);
const b64 = (max) => z.string().min(100).max(max).regex(/^[A-Za-z0-9+/=]+$/);
const bodySchema = z.object({
  shot: z.string().min(1).max(30), // one of the guided shots, or "extra"
  mime: mimeSchema.optional(),
  image: b64(900_000).optional(), // a photo
  frames: z.array(z.object({ mime: mimeSchema, image: b64(450_000) })).min(2).max(4).optional(), // key frames of a short video
});

const plain = (x) => (x && typeof x.toObject === 'function' ? x.toObject() : x);

// POST /reports/:id/inspect -> { result, condition }
// One photo in. The answer says if it is the right, clear photo (or how to retake it) and what problems are visible.
// A new photo for the same shot replaces the old result. The photo itself is never stored.
exports.inspect = async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) return res.status(404).json({ error: 'NOT_FOUND' });
  const r = await Report.findOne({ _id: req.params.id, userId: req.user._id }); // NFR-13
  if (!r) return res.status(404).json({ error: 'NOT_FOUND' });
  if (r.status !== 'DONE') return res.status(409).json({ error: 'REPORT_NOT_READY' });

  const body = bodySchema.parse(req.body);
  const isExtra = body.shot === 'extra';
  const shot = isExtra ? EXTRA_SHOT : SHOT_BY_ID[body.shot];
  if (!shot) return res.status(400).json({ error: 'VALIDATION_ERROR' });
  // a video shot needs frames, every other shot needs one photo
  if (shot.video ? !body.frames : !(body.image && body.mime)) return res.status(400).json({ error: 'VALIDATION_ERROR' });

  const replacing = !isExtra && r.findings.some((f) => f.type === body.shot);
  if (!replacing && r.findings.length >= MAX_PHOTOS) return res.status(409).json({ error: 'PHOTO_LIMIT' });

  const llm = getLLM();
  if (!llm) throw llmError('AI_NOT_CONFIGURED');

  const result = await inspectPhoto({ llm, fields: r.fields, shot, imageBase64: body.image, mime: body.mime, frames: body.frames });
  const id = isExtra ? `extra_${Date.now().toString(36)}` : body.shot;
  const stored = {
    type: id, text: result.message, confidence: result.confidence, status: result.status, quality: result.quality,
    issues: result.issues.map((i) => ({ label: i.label, severity: i.severity, component: i.component, impactPct: i.impactPct })),
  };
  if (result.odometerKm) stored.odometerKm = result.odometerKm;
  r.findings = r.findings.filter((f) => f.type !== id);
  r.findings.push(stored);

  reprice(r);
  await r.save();
  res.status(201).json({ result: { ...result, id }, condition: r.condition });
};

// Works out the condition and the best price again after new evidence.
function reprice(r) {
  r.condition = computeCondition({ findings: r.findings.map(plain), priceRange: plain(r.priceRange), price: r.fields.price });
  r.markModified('condition');
  // the best price to offer depends on the condition: work it out again with the new photo
  if (r.verdict && r.verdict !== 'SUSPICIOUS' && r.priceRange && r.priceRange.low > 0) {
    const pr = plain(r.priceRange);
    r.negotiation = computeNegotiation({
      price: r.fields.price, range: { low: pr.low, mid: pr.mid, high: pr.high },
      flags: (r.flags || []).map(plain), verdict: r.verdict, condition: r.condition,
    });
    r.markModified('negotiation');
  }
}

// POST /reports/:id/describe { text } -> { condition }
// The buyer explains the car's condition in words. A new description is added to the earlier ones.
exports.describe = async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) return res.status(404).json({ error: 'NOT_FOUND' });
  const r = await Report.findOne({ _id: req.params.id, userId: req.user._id });
  if (!r) return res.status(404).json({ error: 'NOT_FOUND' });
  if (r.status !== 'DONE') return res.status(409).json({ error: 'REPORT_NOT_READY' });
  const { text } = z.object({ text: z.string().trim().min(5).max(1000) }).parse(req.body);
  const found = await describeIssues({ llm: getLLM(), text });
  const earlier = r.findings.filter((f) => f.type === 'owner_text').map(plain);
  const issues = mergeIssues(earlier.flatMap((f) => f.issues || []), found);
  const notes = earlier.flatMap((f) => String(f.text || '').split('\n')).filter((n) => n && n !== text);
  r.findings = r.findings.filter((f) => f.type !== 'owner_text');
  r.findings.push({ type: 'owner_text', text: [...notes, text].slice(-10).join('\n'), quality: 'GOOD', confidence: 'LOW', issues });
  reprice(r);
  await r.save();
  res.status(201).json({ condition: r.condition });
};

// POST /reports/:id/reprice -> { condition }
// Works out the price again from everything already saved (photos and description). No AI call.
exports.reprice = async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) return res.status(404).json({ error: 'NOT_FOUND' });
  const r = await Report.findOne({ _id: req.params.id, userId: req.user._id });
  if (!r) return res.status(404).json({ error: 'NOT_FOUND' });
  if (r.status !== 'DONE') return res.status(409).json({ error: 'REPORT_NOT_READY' });
  reprice(r);
  await r.save();
  res.json({ condition: r.condition });
};

// DELETE /reports/:id/describe -> { condition }
// Removes everything the buyer typed about the condition. Photo results stay.
exports.clearDescription = async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) return res.status(404).json({ error: 'NOT_FOUND' });
  const r = await Report.findOne({ _id: req.params.id, userId: req.user._id });
  if (!r) return res.status(404).json({ error: 'NOT_FOUND' });
  if (r.status !== 'DONE') return res.status(409).json({ error: 'REPORT_NOT_READY' });
  r.findings = r.findings.filter((f) => f.type !== 'owner_text');
  reprice(r);
  await r.save();
  res.json({ condition: r.condition });
};

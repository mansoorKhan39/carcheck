const mongoose = require('mongoose');
const { z } = require('zod');
const Report = require('../models/Report');
const { getLLM } = require('../llm');
const { llmError } = require('../llm/errors');
const { analyzePhoto, analyzeFrames, PHOTO_TYPES, VIDEO_TYPES } = require('../services/photoCheck');
const { analyzeXray } = require('../services/xray');

// ~900k base64 characters is about 650 KB of image. The app shrinks photos before sending.
const bodySchema = z.object({
  type: z.enum(Object.keys(PHOTO_TYPES)),
  mime: z.enum(['image/jpeg', 'image/png', 'image/webp']),
  image: z.string().min(100).max(900_000).regex(/^[A-Za-z0-9+/=]+$/),
});

// POST /reports/:id/photos  -> { finding }   (one finding per photo type; a new photo replaces the old finding)
exports.add = async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) return res.status(404).json({ error: 'NOT_FOUND' });
  const r = await Report.findOne({ _id: req.params.id, userId: req.user._id }); // NFR-13
  if (!r) return res.status(404).json({ error: 'NOT_FOUND' });
  if (r.status !== 'DONE') return res.status(409).json({ error: 'REPORT_NOT_READY' });

  const { type, mime, image } = bodySchema.parse(req.body);
  const llm = getLLM();
  if (!llm) throw llmError('AI_NOT_CONFIGURED');

  const finding = await analyzePhoto({ llm, fields: r.fields, type, imageBase64: image, mime });
  r.findings = r.findings.filter((f) => f.type !== type);
  r.findings.push(finding);
  await r.save();
  res.status(201).json({ finding });
};

const videoSchema = z.object({
  type: z.enum(Object.keys(VIDEO_TYPES)),
  frames: z.array(z.object({
    mime: z.enum(['image/jpeg', 'image/png', 'image/webp']),
    image: z.string().min(100).max(450_000).regex(/^[A-Za-z0-9+/=]+$/),
  })).min(2).max(4),
});

// POST /reports/:id/video  -> { finding }   The phone sends 2-4 key frames of the clip, never the video.
exports.addVideo = async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) return res.status(404).json({ error: 'NOT_FOUND' });
  const r = await Report.findOne({ _id: req.params.id, userId: req.user._id }); // NFR-13
  if (!r) return res.status(404).json({ error: 'NOT_FOUND' });
  if (r.status !== 'DONE') return res.status(409).json({ error: 'REPORT_NOT_READY' });

  const { type, frames } = videoSchema.parse(req.body);
  const llm = getLLM();
  if (!llm) throw llmError('AI_NOT_CONFIGURED');

  const finding = await analyzeFrames({ llm, fields: r.fields, type, frames });
  r.findings = r.findings.filter((f) => f.type !== type);
  r.findings.push(finding);
  await r.save();
  res.status(201).json({ finding });
};

const xraySchema = z.object({
  mime: z.enum(['image/jpeg', 'image/png', 'image/webp']),
  image: z.string().min(100).max(900_000).regex(/^[A-Za-z0-9+/=]+$/),
});

// POST /reports/:id/xray  -> { finding, detections }   Detections (boxes) go back to the app only; we keep just the text summary.
exports.xray = async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) return res.status(404).json({ error: 'NOT_FOUND' });
  const r = await Report.findOne({ _id: req.params.id, userId: req.user._id }); // NFR-13
  if (!r) return res.status(404).json({ error: 'NOT_FOUND' });
  if (r.status !== 'DONE') return res.status(409).json({ error: 'REPORT_NOT_READY' });

  const { mime, image } = xraySchema.parse(req.body);
  const llm = getLLM();
  if (!llm) throw llmError('AI_NOT_CONFIGURED');

  const out = await analyzeXray({ llm, fields: r.fields, imageBase64: image, mime });
  const finding = { type: 'xray', text: out.summary, confidence: out.confidence, status: out.status };
  r.findings = r.findings.filter((f) => f.type !== 'xray');
  r.findings.push(finding);
  await r.save();
  res.status(201).json({ finding, detections: out.detections });
};

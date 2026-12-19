// Car X-Ray: one photo of the outside of a car -> visible damage with boxes.
// The AI model returns boxes as [ymin, xmin, ymax, xmax] on a 0-1000 scale. We check every box before the app draws it.
// The photo is never stored: only the short summary is kept (see photo.controller).
const { extractJson } = require('../llm/json');
const { guardText } = require('../agent/guard');
const { llmError } = require('../llm/errors');

const LABELS = ['scratch', 'dent', 'crack', 'rust', 'paint_mismatch', 'broken_light', 'broken_glass', 'tyre_damage', 'other'];
const MAX_DETECTIONS = 8;

const xrayError = (code, status = 422) => Object.assign(new Error(code), { code, status });

const SYSTEM = `You look at ONE photo of the outside of a car and mark visible damage. Reply with JSON only, in exactly this shape:
{"isPersonalDocument": false, "usable": true, "summary": "...", "confidence": "HIGH|MEDIUM|LOW",
 "detections": [{"label": "scratch|dent|crack|rust|paint_mismatch|broken_light|broken_glass|tyre_damage|other", "severity": "LOW|MEDIUM|HIGH", "confidence": "HIGH|MEDIUM|LOW", "box_2d": [ymin, xmin, ymax, xmax]}]}
Rules:
- box_2d uses whole numbers from 0 to 1000, relative to the image: [ymin, xmin, ymax, xmax].
- Mark only damage you can clearly see. Do not mark reflections, shadows, dirt or dust. At most ${MAX_DETECTIONS} detections. An empty list is fine.
- paint_mismatch means one panel has a clearly different colour or shine from the panel next to it. It is only a possible sign of repainting, never proof of an accident.
- If the photo shows a personal document (ID card, CNIC, registration book, papers with a name or number) or a close-up of a person's face, set isPersonalDocument to true and leave the rest empty.
- If light, angle or distance make the photo unclear, set usable to false.
- summary: at most 2 short sentences in plain English. Use words like "possible". Never say the car is safe, undamaged or accident-free. Hidden damage cannot be seen in a photo.`;

const up = (v, allowed, fallback) => (allowed.includes(String(v).toUpperCase()) ? String(v).toUpperCase() : fallback);

// Returns {x, y, w, h} as fractions of the image (0 to 1), or null when the box makes no sense.
function normalizeBox(raw) {
  if (!Array.isArray(raw) || raw.length !== 4) return null;
  const n = raw.map(Number);
  if (n.some((v) => !Number.isFinite(v))) return null;
  let [ymin, xmin, ymax, xmax] = n.map((v) => Math.min(1000, Math.max(0, v)));
  if (ymax - ymin < 8 || xmax - xmin < 8) return null; // too small to be real
  if ((ymax - ymin) * (xmax - xmin) > 900 * 900) return null; // covers almost the whole photo: not a damage box
  return { x: xmin / 1000, y: ymin / 1000, w: (xmax - xmin) / 1000, h: (ymax - ymin) / 1000 };
}

async function analyzeXray({ llm, fields, imageBase64, mime }) {
  if (!llm || typeof llm.vision !== 'function') throw llmError('AI_NOT_CONFIGURED');
  const car = [fields && fields.year, fields && fields.make, fields && fields.model].filter(Boolean).join(' ');
  const res = await llm.vision({
    system: SYSTEM,
    prompt: `The listing says: ${car || 'unknown car'}. Mark the visible damage in this photo and return the JSON.`,
    imageBase64, mime,
  });
  let out;
  try { out = extractJson(res && res.text); } catch (e) { throw xrayError('PHOTO_FAILED'); }
  if (!out || typeof out !== 'object') throw xrayError('PHOTO_FAILED');
  if (out.isPersonalDocument === true || String(out.isPersonalDocument).toLowerCase() === 'true') throw xrayError('PERSONAL_DOCUMENT');

  const usable = !(out.usable === false || String(out.usable).toLowerCase() === 'false');
  const detections = [];
  for (const d of Array.isArray(out.detections) ? out.detections : []) {
    if (detections.length >= MAX_DETECTIONS) break;
    const box = normalizeBox(d && d.box_2d);
    if (!box) continue;
    const label = LABELS.includes(String(d.label)) ? String(d.label) : 'other';
    detections.push({ label, severity: up(d.severity, ['LOW', 'MEDIUM', 'HIGH'], 'LOW'), confidence: up(d.confidence, ['HIGH', 'MEDIUM', 'LOW'], 'LOW'), box });
  }

  let summary = guardText(String(out.summary || '')).text.slice(0, 400);
  let confidence = up(out.confidence, ['HIGH', 'MEDIUM', 'LOW'], 'LOW');
  let status;
  if (!usable) {
    status = 'UNCLEAR'; confidence = 'LOW';
    summary = summary || 'I cannot tell from this photo. Try better light, and stand back so the whole side of the car is in view.';
  } else if (detections.length > 0) {
    status = 'ISSUE';
    summary = summary || `${detections.length} possible damage area${detections.length > 1 ? 's' : ''} marked.`;
  } else {
    status = 'OK';
    summary = summary || 'No damage is visible in this photo. Hidden damage cannot be seen in a photo.';
  }
  return { summary, confidence, status, detections: usable ? detections : [] };
}

module.exports = { analyzeXray, normalizeBox, LABELS, SYSTEM };

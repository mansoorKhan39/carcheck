// Photo check (FR-40..46): one photo -> one short finding with a confidence level.
// The photo lives only in memory for this request. We keep the text finding, never the image (NFR-21).
const { extractJson } = require('../llm/json');
const { guardText } = require('../agent/guard');
const { llmError } = require('../llm/errors');

const PHOTO_TYPES = {
  exterior: 'the outside of the car: does the shape look like the listed make/model, visible dents, paint colour differences between panels, uneven panel gaps, rust',
  engine: 'the engine bay: visible leaks, corrosion, missing parts or covers, a suspiciously freshly washed engine, damaged hoses or wiring',
  tyres: 'a tyre: wear pattern (even or uneven), cracks, and the DOT date code only if it is clearly readable',
  interior: 'the interior: seat, steering wheel and pedal wear compared with the listed mileage, torn or damaged parts',
  dashboard: 'the dashboard: warning lights that are on, and the odometer reading only if it is clearly readable',
  plate: 'the chassis or engine number plate: only whether it is readable and looks original (not scratched or re-stamped)',
};

const VIDEO_TYPES = {
  video_walkaround: 'a slow walk around the whole car: body condition, dents, paint colour differences between panels, uneven panel gaps, rust, tyres',
  video_cold_start: 'the engine being started from cold: the engine bay, any visible leaks or smoke, the colour of exhaust smoke if the exhaust is in view, and dashboard warning lights',
  video_dashboard: 'the dashboard with the ignition on: warning lights that stay on, and the odometer reading only if it is clearly readable',
};

const photoError = (code, status = 422) => Object.assign(new Error(code), { code, status });

const SYSTEM = `You help a used-car buyer look at ONE photo of a car. Reply with JSON only, in exactly this shape:
{"isPersonalDocument": false, "usable": true, "finding": "...", "confidence": "HIGH|MEDIUM|LOW", "status": "OK|ISSUE|UNCLEAR"}
Rules:
- If the photo shows a personal document (ID card, CNIC, registration book, licence, papers with a person's name or number) or a close-up of a person's face, set isPersonalDocument to true and leave finding empty.
- Describe only what is clearly visible. If light, angle or distance make it unclear, set usable to false and say you cannot tell.
- finding: at most 2 short sentences, plain English, no invented numbers.
- Use LOW confidence for anything you are not sure about. Use HIGH only for obvious things.
- status: ISSUE if you clearly see a problem, OK if you see nothing wrong in this photo, UNCLEAR if you cannot tell. OK never means the part is good, only that nothing is visible.
- Never say the car is safe, good, or free of defects. Hidden problems cannot be seen in a photo.`;

function buildPrompt(type, fields = {}) {
  const car = [fields.year, fields.make, fields.model].filter(Boolean).join(' ');
  const km = fields.mileage != null ? `, listed mileage ${fields.mileage} km` : '';
  return `The listing says: ${car || 'unknown car'}${km}.\nThis photo should show ${PHOTO_TYPES[type]}.\nReturn the JSON.`;
}

function finish(res, type) {
  let out;
  try { out = extractJson(res && res.text); } catch (e) { throw photoError('PHOTO_FAILED'); }
  if (!out || typeof out !== 'object') throw photoError('PHOTO_FAILED');

  // 2nd privacy layer on the server (FR-42): nothing is stored when this triggers.
  if (out.isPersonalDocument === true || String(out.isPersonalDocument).toLowerCase() === 'true') {
    throw photoError('PERSONAL_DOCUMENT');
  }

  const usable = !(out.usable === false || String(out.usable).toLowerCase() === 'false');
  let text = guardText(String(out.finding || '')).text.slice(0, 400);
  let confidence = String(out.confidence || '').toUpperCase();
  if (!['HIGH', 'MEDIUM', 'LOW'].includes(confidence)) confidence = 'LOW';
  let status = String(out.status || '').toUpperCase();
  if (!['OK', 'ISSUE', 'UNCLEAR'].includes(status)) status = 'UNCLEAR';
  if (!usable || !text) {
    text = text || 'I cannot tell from this photo. Try better light or another angle, and ask a mechanic to check this part.';
    confidence = 'LOW';
    status = 'UNCLEAR';
  }
  return { type, text, confidence, status };
}

async function analyzePhoto({ llm, fields, type, imageBase64, mime }) {
  if (!llm || typeof llm.vision !== 'function') throw llmError('AI_NOT_CONFIGURED');
  if (!PHOTO_TYPES[type]) throw photoError('VALIDATION_ERROR', 400);

  const res = await llm.vision({ system: SYSTEM, prompt: buildPrompt(type, fields), imageBase64, mime });
  return finish(res, type);
}

const VIDEO_SYSTEM = `${SYSTEM}
- These images are frames taken in order from one short video. Sound is NOT analysed: never comment on noise. Only say what you can see, and say "cannot tell" for anything the frames do not show.`;

// Video check (FR-44/45): the phone sends a few key frames, never the video file itself.
async function analyzeFrames({ llm, fields, type, frames }) {
  if (!llm || typeof llm.vision !== 'function') throw llmError('AI_NOT_CONFIGURED');
  if (!VIDEO_TYPES[type]) throw photoError('VALIDATION_ERROR', 400);
  const car = [fields && fields.year, fields && fields.make, fields && fields.model].filter(Boolean).join(' ');
  const prompt = `The listing says: ${car || 'unknown car'}.\nThese ${frames.length} frames are from a short video showing ${VIDEO_TYPES[type]}.\nReturn the JSON.`;
  const res = await llm.vision({ system: VIDEO_SYSTEM, prompt, images: frames.map((f) => ({ imageBase64: f.image, mime: f.mime })) });
  return finish(res, type);
}

module.exports = { analyzePhoto, analyzeFrames, PHOTO_TYPES, VIDEO_TYPES, SYSTEM };

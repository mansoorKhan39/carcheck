// Photo inspection: ONE photo in, one clear answer out:
//   - is it the right, clear photo? (if not: what to do to retake it)
//   - what problems are visible (with boxes to draw on the photo)
//   - for the odometer: the number shown, checked against the listing
// The photo is never stored. Only the short result is kept with the report.
const { extractJson } = require('../llm/json');
const { guardText } = require('../agent/guard');
const { llmError } = require('../llm/errors');

const PARTS = ['front', 'rear', 'left', 'right', 'engine', 'tyre', 'interior', 'steering', 'dashboard', 'odometer', 'boot', 'underbody', 'plate', 'other'];
const FAMILY_OF_PART = {
  front: 'exterior', rear: 'exterior', left: 'exterior', right: 'exterior', engine: 'engine', tyre: 'tyre',
  interior: 'interior', steering: 'interior', dashboard: 'dashboard', odometer: 'dashboard', boot: 'boot', underbody: 'underbody', plate: 'plate', other: 'other',
};
const FAMILY_NAME = {
  exterior: 'the outside of the car', engine: 'an engine', tyre: 'a tyre', interior: 'the inside of the car', dashboard: 'a dashboard',
  boot: 'a boot', underbody: 'the underside of the car', plate: 'a number plate',
};
const ISSUE_LABELS = ['scratch', 'dent', 'crack', 'rust', 'paint_mismatch', 'broken_light', 'broken_glass', 'tyre_wear', 'tyre_damage',
  'oil_leak', 'corrosion', 'worn_interior', 'warning_light', 'other'];
const MAX_ISSUES = 8;

const inspectError = (code, status = 422) => Object.assign(new Error(code), { code, status });
const up = (v, allowed, fallback) => (allowed.includes(String(v).toUpperCase()) ? String(v).toUpperCase() : fallback);

function systemPrompt(shot, frameCount = 1) {
  const video = frameCount > 1
    ? `\nThese ${frameCount} images are frames, in order, from ONE short video. Judge the whole clip. Sound is NOT analysed: never comment on noise. Only say what you can see. For a video, leave box_2d null.`
    : '';
  return `You help a used-car buyer in Pakistan check ONE photo of a car. The buyer was asked to take this photo: "${shot.title}". They were told: ${shot.guide}${video}
Reply with JSON only, in exactly this shape:
{"isPersonalDocument": false,
 "part": "front|rear|left|right|engine|tyre|interior|steering|dashboard|odometer|boot|underbody|plate|other",
 "quality": "GOOD|RETAKE",
 "retakeReason": "",
 "message": "...",
 "confidence": "HIGH|MEDIUM|LOW",
 "odometerKm": null,
 "issues": [{"label": "${ISSUE_LABELS.join('|')}", "severity": "LOW|MEDIUM|HIGH", "confidence": "HIGH|MEDIUM|LOW", "box_2d": [ymin, xmin, ymax, xmax], "component": "front_bumper|rear_bumper|front_door|rear_door|fender|quarter_panel|bonnet|boot_lid|roof|unknown", "impactPct": 3}]}\nimpactPct is your estimate of how many percent this one problem lowers the resale value of a used car in Pakistan (0.5 to 10).
Rules:
- part: what the photo really shows.
- quality is RETAKE if the photo shows the wrong part, is too dark, blurry, too far, too close, cut off, or has strong glare. Then retakeReason must be ONE short instruction on how to take it again (for example "Open the bonnet fully and shoot from above"), and issues must be empty.
- If quality is GOOD, message is one or two short sentences about what you can see. Plain English.
- issues: only problems you can clearly see. Do not mark reflections, shadows, dirt or dust. At most ${MAX_ISSUES}. box_2d uses whole numbers 0 to 1000 relative to the image, or null when a box does not make sense.
- paint_mismatch means one panel has a clearly different colour or shine from its neighbour. It is only a possible sign of repainting, never proof of an accident.
- odometerKm: the number on the odometer in kilometres, only if the digits are clearly readable, otherwise null.
- If the photo shows a personal document (ID card, CNIC, registration book, papers with a name or number) or a close-up of a person's face, set isPersonalDocument to true and leave the rest empty.
- Use words like "possible". Never say the car is safe, good or free of defects. Hidden problems cannot be seen in a photo.`;
}

// {x, y, w, h} as fractions of the image, or null when the box makes no sense.
function normalizeBox(raw) {
  if (!Array.isArray(raw) || raw.length !== 4) return null;
  const n = raw.map(Number);
  if (n.some((v) => !Number.isFinite(v))) return null;
  const [ymin, xmin, ymax, xmax] = n.map((v) => Math.min(1000, Math.max(0, v)));
  if (ymax - ymin < 8 || xmax - xmin < 8) return null;
  if ((ymax - ymin) * (xmax - xmin) > 900 * 900) return null;
  return { x: xmin / 1000, y: ymin / 1000, w: (xmax - xmin) / 1000, h: (ymax - ymin) / 1000 };
}

async function inspectPhoto({ llm, fields, shot, imageBase64, mime, frames }) {
  if (!llm || typeof llm.vision !== 'function') throw llmError('AI_NOT_CONFIGURED');
  const car = [fields && fields.year, fields && fields.make, fields && fields.model].filter(Boolean).join(' ');
  const isVideo = shot.video === true;
  const res = await llm.vision({
    system: systemPrompt(shot, isVideo ? frames.length : 1),
    prompt: `The listing says: ${car || 'unknown car'}. Check this ${isVideo ? 'video' : 'photo'} and return the JSON.`,
    ...(isVideo ? { images: frames.map((f) => ({ imageBase64: f.image, mime: f.mime })) } : { imageBase64, mime }),
  });
  let out;
  try { out = extractJson(res && res.text); } catch (e) { throw inspectError('PHOTO_FAILED'); }
  if (!out || typeof out !== 'object') throw inspectError('PHOTO_FAILED');
  if (out.isPersonalDocument === true || String(out.isPersonalDocument).toLowerCase() === 'true') throw inspectError('PERSONAL_DOCUMENT');

  const part = PARTS.includes(String(out.part).toLowerCase()) ? String(out.part).toLowerCase() : 'other';
  const seenFamily = FAMILY_OF_PART[part];
  let quality = up(out.quality, ['GOOD', 'RETAKE'], 'RETAKE');
  let retakeReason = guardText(String(out.retakeReason || '')).text.slice(0, 240);

  // The wrong part was photographed: ask for a new photo.
  if (!isVideo && shot.family !== 'any' && seenFamily !== 'other' && seenFamily !== shot.family && !(shot.id === 'steering' && seenFamily === 'dashboard')) {
    quality = 'RETAKE';
    retakeReason = `This looks like ${FAMILY_NAME[seenFamily] || 'something else'}, not "${shot.title.toLowerCase()}". ${shot.guide}`;
  }

  let issues = [];
  let message = '';
  let odometerKm = null;
  if (quality === 'RETAKE') {
    retakeReason = retakeReason || `This photo is not clear enough. ${shot.guide}`;
    message = retakeReason;
  } else {
    for (const d of Array.isArray(out.issues) ? out.issues : []) {
      if (issues.length >= MAX_ISSUES) break;
      const label = ISSUE_LABELS.includes(String(d && d.label)) ? String(d.label) : 'other';
      const issue = { label, severity: up(d && d.severity, ['LOW', 'MEDIUM', 'HIGH'], 'LOW'), confidence: up(d && d.confidence, ['HIGH', 'MEDIUM', 'LOW'], 'LOW') };
      if (d && d.component) issue.component = String(d.component).slice(0, 40);
      if (d && Number(d.impactPct) > 0) issue.impactPct = Number(d.impactPct);
      const box = isVideo ? null : normalizeBox(d && d.box_2d); // boxes make no sense across the frames of a video
      if (box) issue.box = box;
      issues.push(issue);
    }
    message = guardText(String(out.message || '')).text.slice(0, 400);

    // Odometer check: the number in the photo against the number in the listing.
    const km = Number(out.odometerKm);
    if (shot.family === 'dashboard' && Number.isFinite(km) && km > 0 && km < 2_000_000) {
      odometerKm = Math.round(km);
      const listed = fields && Number(fields.mileage);
      if (listed > 0 && Math.abs(odometerKm - listed) > 3000 && Math.abs(odometerKm - listed) / listed > 0.05) {
        issues.push({ label: 'odometer_mismatch', severity: 'HIGH', confidence: 'MEDIUM' });
        message = `${message} The odometer shows ${odometerKm.toLocaleString('en-US')} km but the listing says ${listed.toLocaleString('en-US')} km.`.trim();
      }
    }
    if (!message) message = issues.length ? `${issues.length} possible problem${issues.length > 1 ? 's' : ''} marked.` : 'This photo is clear. Nothing wrong is visible in it.';
  }

  const status = quality === 'RETAKE' ? 'UNCLEAR' : issues.length ? 'ISSUE' : 'OK';
  const confidence = quality === 'RETAKE' ? 'LOW' : up(out.confidence, ['HIGH', 'MEDIUM', 'LOW'], 'MEDIUM');
  return { shot: shot.id, part, quality, retakeReason: quality === 'RETAKE' ? retakeReason : '', message, status, confidence, issues, odometerKm };
}

module.exports = { inspectPhoto, normalizeBox, ISSUE_LABELS, systemPrompt };

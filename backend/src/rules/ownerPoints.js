// "What to say to the owner": plain English bullet points built from the report (no AI writing involved).
const { buildSellerQuestions } = require('./questions');
const { SHOT_BY_ID } = require('./shots');

const fmt = (n) => Number(n).toLocaleString('en-US');

const ISSUE_ASK = {
  scratch: (w) => `The photo of the ${w} shows a possible scratch. When did it happen, and was the panel repainted?`,
  dent: (w) => `The photo of the ${w} shows a possible dent. Was it repaired, and was there an accident?`,
  crack: (w) => `The photo of the ${w} shows a possible crack. How did it happen, and has it been repaired?`,
  paint_mismatch: (w) => `The paint on the ${w} may not match the next panel. Has this panel been repainted or replaced?`,
  rust: (w) => `There may be rust near the ${w}. Has the car been repaired for rust, and where was it kept?`,
  corrosion: (w) => `There may be corrosion near the ${w}. Has it been cleaned or repaired?`,
  oil_leak: (w) => `There may be an oil or fluid leak in the ${w}. When was the last service, and was the leak fixed?`,
  tyre_wear: (w) => `The ${w} looks worn. When were the tyres last changed?`,
  tyre_damage: (w) => `The ${w} looks damaged. When was it last changed or repaired?`,
  broken_light: (w) => `A light looks broken in the ${w}. Was this from an accident, and will it be replaced?`,
  broken_glass: (w) => `The glass looks broken in the ${w}. Was this from an accident, and will it be replaced?`,
  worn_interior: (w) => `The inside looks worn (${w}). Does the wear match the kilometres on the car?`,
  warning_light: (w) => `A warning light may be on (${w}). Why is it on, and has the car been scanned?`,
  odometer_mismatch: () => 'The odometer shows a different number from the listing. Please explain, and show service records.',
  other: (w) => `The photo of the ${w} shows something unusual. Can you explain it?`,
};

function buildOwnerPoints(report) {
  const fields = report.fields || {};
  const flags = report.flags || [];
  const findings = report.findings || [];

  // 1) What to ask: the fixed questions, then one question for every problem seen in the photos.
  const ask = buildSellerQuestions(fields, flags).map((q) => q.en);
  const seen = new Set();
  for (const f of findings) {
    if (f.quality === 'RETAKE' || f.type === 'owner_text') continue;
    const where = ((SHOT_BY_ID[f.type] && SHOT_BY_ID[f.type].title) || 'car').toLowerCase();
    for (const i of f.issues || []) {
      const key = `${i.label}|${f.type}`;
      if (seen.has(key)) continue;
      seen.add(key);
      ask.unshift((ISSUE_ASK[i.label] || ISSUE_ASK.other)(where)); // photo problems go first
    }
  }

  // 2) What to say about the price.
  const price = [];
  const r = report.priceRange;
  if (r && r.low && r.high) price.push(`Cars like this usually sell for PKR ${fmt(r.low)} to PKR ${fmt(r.high)} (all conditions).`);
  const c = report.condition;
  if (c && c.band) price.push(`For this car's condition (${String(c.gradeText || '').toLowerCase()}), a fair price is PKR ${fmt(c.band.low)} to PKR ${fmt(c.band.high)}.`);
  const n = report.negotiation;
  if (n && n.target) {
    price.push(`Start your offer at about PKR ${fmt(n.target)}.`);
    price.push(`Do not pay more than PKR ${fmt(n.walkAway)}. ${n.walkAwayReason || ''}`.trim());
  }
  if (c && c.priceVerdict === 'ABOVE') price.push('Tell the owner the price is above what this condition is worth, and point to the problems in the photos.');
  if (findings.some((f) => f.type !== 'owner_text' && (f.issues || []).length > 0)) price.push('Use every problem seen in the photos to ask for a lower price.');
  price.push('Ask to have your own mechanic check the car before you pay. Never pay an advance before you see the car and the papers.');

  return { ask: ask.slice(0, 14), price };
}

module.exports = { buildOwnerPoints };

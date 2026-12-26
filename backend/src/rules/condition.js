// Condition-based price: the model gives one market range for cars of ALL conditions (low, middle, high).
// Cars in worse condition sell in the lower part of that range, cars in better condition in the upper part.
// So once we know the condition from the photos, we narrow the range to the matching part of it.
// This is a rule of thumb, not a measured repair cost: the app says so.
const { GROUPS, GROUP_NAMES } = require('./shots');
const { percentFor, MAX_TOTAL } = require('./valueImpact');
const { buildRepairs, isDent, source: REPAIR_SOURCE } = require('./repairCosts');

const WEIGHT = { HIGH: 3, MEDIUM: 2, LOW: 1 };
const GRADE_TEXT = {
  A: 'Looks excellent in the photos',
  B: 'Good, with minor issues',
  C: 'Fair, with several issues',
  D: 'Poor, with serious issues',
};
const round10k = (n) => Math.round(n / 10000) * 10000;
const lakhText = (n) => `${(n / 100000).toFixed(1)} lakh`;

// Plain words for why the condition estimate is above or below the middle market price.
function explain({ problems, points, grade, estimate, market }) {
  const found = problems ? `${problems} problem${problems > 1 ? 's' : ''} found (${points} points, grade ${grade})` : `No problems found (grade ${grade})`;
  const diff = estimate - market;
  if (diff === 0) return `${found}. The estimate equals the middle market price of ${lakhText(market)}.`;
  return `${found}. The estimate is ${lakhText(Math.abs(diff))} ${diff > 0 ? 'higher' : 'lower'} than the middle market price of ${lakhText(market)}.`;
}

function bandFor(grade, { low, mid, high }) {
  const lowHalf = (mid - low) * 0.5;
  const highHalf = (high - mid) * 0.5;
  switch (grade) {
    case 'A': return { low: mid, high };
    case 'B': return { low: low + lowHalf, high: mid + highHalf };
    case 'C': return { low, high: mid };
    default: return { low: low - (mid - low) * 0.3, high: low + lowHalf }; // D
  }
}

function computeCondition({ findings = [], priceRange, price }) {
  const usable = findings.filter((f) => f && f.quality !== 'RETAKE');
  const covered = [];
  const missing = [];
  for (const [name, g] of Object.entries(GROUPS)) {
    (usable.filter((f) => g.shots.includes(f.type)).length >= g.need ? covered : missing).push(name);
  }
  const coverage = covered.length / Object.keys(GROUPS).length;
  let points = 0;
  for (const f of usable) {
    let p = 0;
    // dents never lower the price: they are shown as a separate repair cost
    for (const i of f.issues || []) if (!isDent(i)) p += WEIGHT[i.severity] || 1;
    points += Math.min(p, f.type === 'owner_text' ? 30 : 4); // one photo cannot count for more than 4 points
  }
  const told = usable.some((f) => f.type === 'owner_text');
  const photos = findings.filter((f) => f && f.type !== 'owner_text').length;
  const basis = told ? (photos ? 'BOTH' : 'DESCRIPTION') : 'PHOTOS';
  // every problem that counted, with where it was seen (the app shows these as the reasons)
  const reasons = usable.flatMap((f) => (f.issues || []).filter((i) => !isDent(i)).map((i) => ({ part: f.type, label: i.label, severity: i.severity, points: WEIGHT[i.severity] || 1 })));
  const dented = usable.some((f) => (f.issues || []).some(isDent));
  const base = { coverage, covered, missing, points, photos, basis, reasons, repairs: buildRepairs(usable), repairSource: REPAIR_SOURCE };
  if (!told && coverage < 0.6) {
    return { ...base, grade: 'NOT_ENOUGH', message: `Add clear photos of ${missing.map((m) => GROUP_NAMES[m]).slice(0, 3).join(', ')} to get a price for this car's condition.` };
  }
  let grade;
  if (points === 0) grade = coverage === 1 && !dented ? 'A' : 'B'; // never "excellent" without full photo evidence
  else if (points <= 3) grade = 'B';
  else if (points <= 7) grade = 'C';
  else grade = 'D';

  const r = priceRange && priceRange.low > 0 && priceRange.high >= priceRange.low ? { low: priceRange.low, mid: priceRange.mid || (priceRange.low + priceRange.high) / 2, high: priceRange.high } : null;
  if (!r) return { ...base, grade, gradeText: GRADE_TEXT[grade], message: 'No market range is available for this car.' };
  const raw = bandFor(grade, r);
  const band = { low: round10k(raw.low), high: round10k(raw.high) };
  let priceVerdict = 'WITHIN';
  if (price < band.low) priceVerdict = 'BELOW';
  else if (price > band.high) priceVerdict = 'ABOVE';
  const message = {
    BELOW: 'The asking price is below the range for this condition. That is good if the papers and the owner check out. Ask why it is cheap.',
    WITHIN: "The asking price is in line with this car's condition.",
    ABOVE: 'The asking price is higher than the range for this condition. Use the problems you found to ask for a lower price.',
  }[priceVerdict];
  // Each problem (counted once, dents excluded) takes a share off the middle market price.
  // Only a fully photographed car with no problems (grade A) is placed above the middle.
  const dentOnly = dented && points === 0; // dents are priced separately, as repair costs
  const { mergeIssues } = require('../services/describe'); // required here: describe.js also loads the rules folder
  const counted = mergeIssues([], usable.flatMap((f) => f.issues || []).filter((i) => !isDent(i)));
  const total = Math.min(MAX_TOTAL, counted.reduce((sum, i) => sum + percentFor(i), 0));
  const estimate = round10k(grade === 'A' ? (r.mid + r.high) / 2 : r.mid * (1 - total / 100));
  band.low = Math.min(band.low, estimate);
  band.high = Math.max(band.high, estimate);
  const cuts = counted.map((i) => `${i.label} -${lakhText((r.mid * percentFor(i)) / 100)}`).join(', ');
  let gradeText = told ? GRADE_TEXT[grade].replace(' in the photos', '') : GRADE_TEXT[grade];
  const marketEstimate = round10k(r.mid);
  let why = explain({ problems: reasons.length, points, grade, estimate, market: marketEstimate });
  if (dentOnly) {
    gradeText = 'Body damage found: see the repair estimate';
    why = 'Dents are not deducted from the price. See the repair estimate.';
  } else if (cuts) why += ` Estimated effect, not a quote: ${cuts}.`;
  if (!dentOnly && dented) why += ' Dents are not deducted: see the repair estimate.';
  return { ...base, grade, gradeText, band, estimate, priceVerdict, message, marketEstimate, why };
}

module.exports = { computeCondition, bandFor, GRADE_TEXT };

// How much each problem lowers the market value. The AI suggests a percentage; these limits keep it sensible.
// If the AI gave nothing, the backup value for that severity is used. These are estimates, not quotes.
const LIMITS = { LOW: [0.5, 2], MEDIUM: [1.5, 5], HIGH: [4, 10] };
const BACKUP = { LOW: 1, MEDIUM: 3, HIGH: 6 };
const MAX_TOTAL = 35;

function percentFor(issue) {
  const [min, max] = LIMITS[issue.severity] || LIMITS.LOW;
  const ai = Number(issue.impactPct);
  return ai > 0 ? Math.min(max, Math.max(min, ai)) : BACKUP[issue.severity] || BACKUP.LOW;
}

module.exports = { percentFor, MAX_TOTAL };

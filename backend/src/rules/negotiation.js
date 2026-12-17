const K = require('./constants');
const { assertInputs, isPos } = require('./verdict');

const round = (n) => Math.round(n / K.ROUND_TO) * K.ROUND_TO;

// FR-36: negotiation target and walk-away price from the fair range and the flags.
function computeNegotiation({ price, range, flags = [], verdict }) {
  assertInputs(price, range);
  if (verdict === 'SUSPICIOUS') {
    return {
      target: null, walkAway: null, flagDiscount: 0,
      note: 'Verdict is SUSPICIOUS: verify the car and the seller before negotiating any price.',
    };
  }
  const mid = isPos(range.mid) ? range.mid : (range.low + range.high) / 2;
  const discount = Math.min(
    K.MAX_FLAG_DISCOUNT,
    flags.reduce((sum, f) => sum + (K.FLAG_DISCOUNT[f.severity] || 0), 0)
  );
  const floor = range.low * (1 - K.FLOOR_BELOW_LOW);
  const wanted = Math.max(mid * (1 - discount), floor);
  const walkAway = price <= range.high ? price : range.high; // never pay above the fair range
  const target = Math.min(round(wanted), walkAway);
  return {
    target, walkAway, flagDiscount: discount,
    note: price <= target ? 'The asking price is already at or below the target.' : '',
  };
}

module.exports = { computeNegotiation };

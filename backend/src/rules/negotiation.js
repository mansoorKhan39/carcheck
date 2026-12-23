const K = require('./constants');
const { assertInputs, isPos } = require('./verdict');

const round = (n) => Math.round(n / K.ROUND_TO) * K.ROUND_TO;
const fmt = (n) => Number(n).toLocaleString('en-US');

// The offer to open with, and the most to pay (walk-away). Both are ALWAYS below the asking price, and the walk-away comes with a reason:
//  - never above what the car is worth: the top of the fair range for its condition (from the photos) or, without photos, the market range
//  - always some room below the asking price: 2% at least, and 1% more for every problem point found in the photos (at most 10%)
// condition: the result of computeCondition (optional).
function computeNegotiation({ price, range, flags = [], verdict, condition }) {
  assertInputs(price, range);
  if (verdict === 'SUSPICIOUS') {
    return {
      target: null, walkAway: null, flagDiscount: 0, walkAwayReason: '',
      note: 'Verdict is SUSPICIOUS: verify the car and the seller before negotiating any price.',
    };
  }
  const mid = isPos(range.mid) ? range.mid : (range.low + range.high) / 2;
  const discount = Math.min(
    K.MAX_FLAG_DISCOUNT,
    flags.reduce((sum, f) => sum + (K.FLAG_DISCOUNT[f.severity] || 0), 0)
  );
  const hasCondition = !!(condition && condition.band && condition.band.high > 0);
  const cap = hasCondition ? condition.band.high : range.high;
  const points = hasCondition ? condition.points || 0 : 0;

  // most to pay: below the asking price, and not above what the car is worth
  const room = Math.min(0.10, 0.02 + 0.01 * points);
  let walkAway = Math.min(cap, round(price * (1 - room)));
  if (walkAway >= price) walkAway = price - K.ROUND_TO;
  const capped = price * (1 - room) > cap;

  // opening offer: a bit lower than the most to pay
  const floor = range.low * (1 - K.FLOOR_BELOW_LOW);
  const wantedBase = hasCondition ? condition.band.low + (condition.band.high - condition.band.low) * 0.4 : mid * (1 - discount);
  let target = Math.min(round(Math.max(wantedBase, floor)), round(walkAway * 0.97));
  if (target > walkAway) target = walkAway;

  const where = hasCondition ? `the top of the fair range for a car in this condition (PKR ${fmt(condition.band.low)} to PKR ${fmt(condition.band.high)})` : `the top of the market range (PKR ${fmt(range.low)} to PKR ${fmt(range.high)})`;
  const walkAwayReason = capped
    ? `The asking price is above ${where}. Paying more than PKR ${fmt(walkAway)} means paying more than the car is worth.`
    : `The asking price is already inside ${where}, but you should never pay full price. PKR ${fmt(walkAway)} is ${Math.round((1 - walkAway / price) * 100)}% below it${points > 0 ? `, because ${condition.basis === 'DESCRIPTION' || condition.basis === 'BOTH' ? 'the car has problems' : 'the photos show problems'} you can use to ask for less` : ', which leaves room to bargain'}.`;
  return {
    target, walkAway, flagDiscount: discount, walkAwayReason,
    note: '',
  };
}

module.exports = { computeNegotiation };

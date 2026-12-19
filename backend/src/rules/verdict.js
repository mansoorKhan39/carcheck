const K = require('./constants');

const isPos = (n) => typeof n === 'number' && Number.isFinite(n) && n > 0;

function assertInputs(price, range) {
  if (!isPos(price)) throw new TypeError('price must be a positive number');
  if (!range || !isPos(range.low) || !isPos(range.high) || range.low > range.high) {
    throw new TypeError('range must have positive low <= high');
  }
}

// FR-21: verdict by PURE rules (no AI). Same input always gives the same output.
// ncp: the price range comes from registered cars; NCP cars normally sell for less, so a low price is not a sign of trouble.
function decideVerdict({ price, range, anomaly, ncp = false }) {
  assertInputs(price, range);
  const a = anomaly || {};
  const ratio =
    typeof a.priceRatio === 'number' && Number.isFinite(a.priceRatio)
      ? a.priceRatio
      : price / ((range.low + range.high) / 2) - 1;
  const hasReasons = Array.isArray(a.reasonCodes) && a.reasonCodes.length > 0;

  if (!ncp && ratio <= -K.PRICE_FAR_BELOW) return 'SUSPICIOUS';
  if (a.isAnomaly === true && hasReasons) return 'SUSPICIOUS';
  if (price > range.high * (1 + K.OVERPRICED_MARGIN)) return 'OVERPRICED';
  if (price < range.low) return ncp ? 'FAIR' : 'GOOD_DEAL';
  return 'FAIR';
}

module.exports = { decideVerdict, isPos, assertInputs };

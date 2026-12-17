// All thresholds of the business rules. These are OUR choices (not scientific constants).
module.exports = {
  PRICE_FAR_BELOW: 0.30,        // asking price 30%+ below the ML estimate => SUSPICIOUS (same as ML service)
  OVERPRICED_MARGIN: 0.05,      // price more than 5% above the top of the range => OVERPRICED
  FLAG_DISCOUNT: { HIGH: 0.04, MEDIUM: 0.02, LOW: 0.005 }, // negotiation discount per flag
  MAX_FLAG_DISCOUNT: 0.15,
  FLOOR_BELOW_LOW: 0.05,        // never suggest a target below 95% of the range's low end
  SEVERITY_ORDER: { HIGH: 0, MEDIUM: 1, LOW: 2 },
  MISSING_DETAIL_SEVERITY: { city: 'MEDIUM', fuel: 'LOW', transmission: 'LOW', engineCc: 'LOW' },
  LOW_DATA_COUNT: 10,           // fewer similar listings than this => LOW_DATA flag
  ROUND_TO: 10000,
};

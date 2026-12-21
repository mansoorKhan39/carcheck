const { fmt } = require('./_car');
const { computeNegotiation } = require('../../rules/negotiation');
module.exports = {
  name: 'compute_negotiation_target',
  description: 'Compute a negotiation target price and a walk-away price from the fair range and the red flags. Needs detect_anomalies first. Takes no arguments.',
  requires: ['detect_anomalies'],
  required: true,
  async run(ctx) {
    const { fields, state } = ctx;
    const p = state.prediction;
    state.negotiation = computeNegotiation({
      price: fields.price, range: { low: p.fair_low, mid: p.fair_mid, high: p.fair_high }, flags: state.flags, verdict: state.verdict,
    });
    return state.negotiation;
  },
  summarize: (r) => (r.target ? `Offer PKR ${fmt(r.target)}, never pay more than PKR ${fmt(r.walkAway)}` : r.note),
};

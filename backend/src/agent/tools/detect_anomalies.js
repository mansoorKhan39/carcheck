const { carPayload } = require('./_car');
const { buildFlags } = require('../../rules/flags');
const { decideVerdict } = require('../../rules/verdict');
module.exports = {
  name: 'detect_anomalies',
  description: 'Check the listing for anomalies (price far below the fair range, mileage too low for the age, missing details), build the red flags with evidence and decide the verdict by fixed rules. Needs predict_fair_price first. Takes no arguments.',
  requires: ['predict_fair_price'],
  required: true,
  async run(ctx) {
    const { fields, state, services } = ctx;
    const anomaly = await services.ml.anomaly({ ...carPayload(fields), price: fields.price });
    const ncp = fields.ncp === true;
    // NCP cars are cheaper than registered cars: a low price alone is not an anomaly for them.
    const reasons = ncp ? anomaly.reasons.filter((r) => r.code !== 'PRICE_FAR_BELOW_RANGE') : anomaly.reasons;
    const isAnomaly = ncp ? reasons.length > 0 : anomaly.is_anomaly;
    const flags = buildFlags({ fields, prediction: state.prediction, anomaly: { ...anomaly, reasons } });
    const range = { low: state.prediction.fair_low, mid: state.prediction.fair_mid, high: state.prediction.fair_high };
    const verdict = decideVerdict({
      price: fields.price, range, ncp,
      anomaly: { isAnomaly, priceRatio: anomaly.price_ratio, reasonCodes: reasons.map((r) => r.code) },
    });
    Object.assign(state, { anomaly: ncp ? { ...anomaly, is_anomaly: isAnomaly } : anomaly, flags, verdict });
    return { verdict, redFlags: flags.slice(0, 5).map((f) => ({ title: f.title, severity: f.severity, evidence: f.evidence })), totalFlags: flags.length };
  },
  summarize: (r) => `Verdict ${r.verdict} with ${r.totalFlags} red flag(s)`,
};

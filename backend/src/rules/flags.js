const K = require('./constants');

const TITLES = {
  PRICE_FAR_BELOW_RANGE: 'Price far below the fair range',
  MILEAGE_TOO_LOW_FOR_AGE: "Mileage unusually low for the car's age",
};
const FIELD_LABEL = { city: 'city', fuel: 'fuel type', transmission: 'transmission', engineCc: 'engine size' };

const isMissing = (v) =>
  v === undefined || v === null || v === '' || (typeof v === 'string' && v.trim().toLowerCase() === 'unknown');

// FR-23 + FR-24: every flag has severity, confidence and evidence taken from real data.
function buildFlags({ fields, prediction, anomaly }) {
  const flags = [];
  const conf = (prediction && prediction.confidence) || 'LOW';

  for (const r of (anomaly && anomaly.reasons) || []) {
    flags.push({
      code: r.code,
      title: TITLES[r.code] || r.code,
      severity: r.severity,
      confidence: conf,
      evidence: r.evidence,
    });
  }

  if (prediction && prediction.known_model === false) {
    flags.push({
      code: 'UNKNOWN_MODEL',
      title: 'Car model not in our data',
      severity: 'MEDIUM',
      confidence: 'HIGH',
      evidence: `There are 0 records of ${fields.make} ${fields.model} in the training data, so the price estimate is unreliable.`,
    });
  } else if (prediction && prediction.comparable_count < K.LOW_DATA_COUNT) {
    flags.push({
      code: 'LOW_DATA',
      title: 'Few similar listings',
      severity: 'LOW',
      confidence: 'HIGH',
      evidence: `Only ${prediction.comparable_count} similar listings of this model are in the training data.`,
    });
  }

  if (fields.ncp === true) {
    flags.push({
      code: 'NCP_STATUS',
      title: 'NCP (non-customs-paid) vehicle',
      severity: 'HIGH',
      confidence: 'HIGH',
      evidence: 'The seller says this car is NCP. Its legal status can be unclear and the rules have changed over the years. CarCheck cannot confirm it. Verify the papers with the KP Excise and Taxation Department and with Customs before paying.',
    });
  }

  for (const key of Object.keys(K.MISSING_DETAIL_SEVERITY)) {
    if (isMissing(fields[key])) {
      flags.push({
        code: 'MISSING_DETAIL',
        field: key,
        title: `Missing detail: ${FIELD_LABEL[key]}`,
        severity: K.MISSING_DETAIL_SEVERITY[key],
        confidence: 'HIGH',
        evidence: `The listing does not state the ${FIELD_LABEL[key]}. Ask the seller before the visit.`,
      });
    }
  }

  return flags.sort((a, b) => K.SEVERITY_ORDER[a.severity] - K.SEVERITY_ORDER[b.severity]);
}

module.exports = { buildFlags, isMissing };

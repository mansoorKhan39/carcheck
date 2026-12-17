// Talks to the Python FastAPI service. Set ML_SERVICE_URL (and ML_API_KEY if you set one there).
function mlError(code = 'ML_UNAVAILABLE') {
  return Object.assign(new Error(code), { status: 503, code });
}

async function call(path, body) {
  const base = process.env.ML_SERVICE_URL;
  if (!base) throw mlError('ML_NOT_CONFIGURED');
  const headers = { 'Content-Type': 'application/json' };
  if (process.env.ML_API_KEY) headers['X-ML-KEY'] = process.env.ML_API_KEY;
  let res;
  try {
    res = await fetch(base.replace(/\/$/, '') + path, {
      method: 'POST', headers, body: JSON.stringify(body), signal: AbortSignal.timeout(25000),
    });
  } catch (e) {
    throw mlError();
  }
  if (!res.ok) throw mlError();
  return res.json();
}

module.exports = {
  predict: (car) => call('/predict', car),
  anomaly: (carWithPrice) => call('/anomaly', carWithPrice),
};

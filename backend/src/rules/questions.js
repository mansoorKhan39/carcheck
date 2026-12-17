// Seller questions are fixed, reviewed text (not invented by the AI). Specific ones are added from the flags.
const BASE = [
  { key: 'accident', en: 'Has the car ever been in an accident?', ru: 'Kya gaari ka kabhi accident hua hai?' },
  { key: 'repaint', en: 'Has any panel been repainted or replaced?', ru: 'Kya koi panel repaint ya tabdeel hua hai?' },
  { key: 'engine', en: 'Is the engine original, and has it ever been opened or replaced?', ru: 'Kya engine original hai, aur kya kabhi khola ya badla gaya hai?' },
  { key: 'owners', en: 'How many owners has it had, and since when do you own it?', ru: 'Aap se pehle kitne owners the, aur aap ke paas kab se hai?' },
  { key: 'papers', en: "Are the registration book and all papers in the owner's name, and are token taxes paid?", ru: 'Kya registration book aur tamam kaghzat owner ke naam par hain, aur token tax ada hai?' },
  { key: 'mechanic', en: 'Can I have the car checked by my own mechanic or an inspection centre before paying?', ru: 'Kya main payment se pehle apne mechanic ya inspection centre se gaari check kara sakta hoon?' },
  { key: 'service', en: 'Is there any service history or workshop record?', ru: 'Kya service history ya workshop record maujood hai?' },
  { key: 'why', en: 'Why are you selling the car?', ru: 'Aap gaari kyun bech rahe hain?' },
];

const MISSING = {
  city: { key: 'q_city', en: 'Which city is the car registered in?', ru: 'Gaari kis city mein registered hai?' },
  fuel: { key: 'q_fuel', en: 'What fuel does it run on (petrol, hybrid, CNG)?', ru: 'Gaari kis fuel par chalti hai (petrol, hybrid, CNG)?' },
  transmission: { key: 'q_trans', en: 'Is it manual or automatic?', ru: 'Gaari manual hai ya automatic?' },
  engineCc: { key: 'q_cc', en: 'What is the engine size (cc)?', ru: 'Engine ka size (cc) kitna hai?' },
};

const BY_CODE = {
  PRICE_FAR_BELOW_RANGE: { key: 'q_cheap', en: 'Why is the price much lower than similar cars?', ru: 'Is gaari ki qeemat doosri milti julti gaariyon se itni kam kyun hai?' },
  MILEAGE_TOO_LOW_FOR_AGE: { key: 'q_km', en: 'Do you have service records or old inspection reports that support the mileage?', ru: 'Kya service records ya purani inspection reports hain jo mileage ki tasdeeq karein?' },
};

const MAX_QUESTIONS = 12;

function buildSellerQuestions(fields, flags = []) {
  const specific = [];
  for (const f of flags) {
    if (f.code === 'MISSING_DETAIL' && MISSING[f.field]) specific.push(MISSING[f.field]);
    else if (BY_CODE[f.code]) specific.push(BY_CODE[f.code]);
  }
  const seen = new Set();
  return [...specific, ...BASE].filter((q) => (seen.has(q.key) ? false : seen.add(q.key))).slice(0, MAX_QUESTIONS);
}

module.exports = { buildSellerQuestions };

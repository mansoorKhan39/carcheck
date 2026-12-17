// Deterministic fallback drafts (used when no AI is configured or the AI output fails the checks).
const titleCase = (s) => String(s).replace(/\b\w/g, (c) => c.toUpperCase());
const pkr = (n) => `PKR ${Number(n).toLocaleString('en-US')}`;

function templateMessages({ fields, negotiation, questions }) {
  const car = `${fields.year} ${titleCase(fields.make)} ${titleCase(fields.model)}`;
  const qs = questions.slice(0, 6);
  const target = negotiation && negotiation.target;
  const en = [
    `Assalam o Alaikum. I am interested in your ${car} listed at ${pkr(fields.price)}. Before I visit, could you please answer a few questions:`,
    ...qs.map((q, i) => `${i + 1}. ${q.en}`),
    target ? `If everything checks out, I can offer around ${pkr(target)}.` : '',
    'I would also like my own mechanic to inspect the car before any payment. Thank you.',
  ].filter(Boolean).join('\n');
  const romanUrdu = [
    `Assalam o Alaikum. Mujhe aap ki ${car} (${pkr(fields.price)}) mein dilchaspi hai. Dekhne se pehle in sawalon ke jawab de dein:`,
    ...qs.map((q, i) => `${i + 1}. ${q.ru}`),
    target ? `Agar sab theek nikla to main taqreeban ${pkr(target)} de sakta hoon.` : '',
    'Main payment se pehle apne mechanic se gaari check karwana chahta hoon. Shukriya.',
  ].filter(Boolean).join('\n');
  return { en, romanUrdu };
}

module.exports = { templateMessages };

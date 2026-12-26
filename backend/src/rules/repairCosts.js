// Repair-cost estimates. Prices live in ../data/repair-costs.json: edit that file, not this one.
// They are shown next to the market value and are never subtracted from it.
const PRICES = require('../data/repair-costs.json');

const isDent = (i) => /(^|[^a-z])dent(s|ed)?($|[^a-z])/i.test(String((i && i.label) || ''));
const PAINT_DAMAGE = /scratch|paint|crack|rust/i;
const PARTS = [
  ['bumper', /bumper/], ['door', /door|darwaz/], ['fender', /fender|mud ?guard/], ['quarter panel', /quarter/],
  ['bonnet', /bonnet|hood/], ['boot lid', /boot|trunk|dig+i|dikk?i/], ['roof', /roof/],
];

// Which body part is it? Uses the part named by the AI or the buyer, plus the side the photo was taken from.
function componentOf(issue, shot) {
  const text = `${issue.component || ''} ${issue.label || ''}`.toLowerCase().replace(/_/g, ' ');
  const found = PARTS.find(([, re]) => re.test(text));
  if (!found) return null;
  const name = found[0];
  const c = { name, end: null, side: null };
  if (name === 'bumper' || name === 'door') {
    if (/front|agla|agli|agay/.test(text)) c.end = 'front';
    else if (/rear|back|pichl|pech/.test(text)) c.end = 'rear';
    else if (name === 'bumper' && (shot === 'front' || shot === 'rear')) c.end = shot;
  }
  if (name === 'door' || name === 'fender' || name === 'quarter panel') {
    if (/left/.test(text)) c.side = 'left';
    else if (/right/.test(text)) c.side = 'right';
    else if (shot === 'left' || shot === 'right') c.side = shot;
  }
  return c;
}

const title = (s) => s.charAt(0).toUpperCase() + s.slice(1);
const nameOf = (c) => [c.end, c.side, c.name].filter(Boolean).join(' ');
// "door" is the same damage as "front left door": the less exact one is dropped
const covers = (exact, vague) => exact !== vague && exact.name === vague.name
  && (!vague.end || vague.end === exact.end) && (!vague.side || vague.side === exact.side);

function buildRepairs(findings) {
  const parts = new Map();
  const others = new Map();
  for (const f of findings) {
    for (const i of f.issues || []) {
      const c = componentOf(i, f.type);
      if (!c) {
        const label = isDent(i) ? 'Dent (part not identified)' : title(String(i.label).replace(/_/g, ' '));
        others.set(label.toLowerCase(), label);
        continue;
      }
      const p = parts.get(nameOf(c)) || { c, dent: false, paint: false, serious: false, other: false };
      if (isDent(i)) {
        p.dent = true;
        if (i.severity !== 'LOW') p.serious = true;
        if (PAINT_DAMAGE.test(i.label)) p.paint = true;
      } else if (PAINT_DAMAGE.test(i.label)) p.paint = true;
      else p.other = true;
      parts.set(nameOf(c), p);
    }
  }
  const all = [...parts.values()];
  for (const vague of [...all]) {
    const exact = all.find((x) => covers(x.c, vague.c));
    if (!exact) continue;
    for (const k of ['dent', 'paint', 'serious', 'other']) exact[k] = exact[k] || vague[k];
    all.splice(all.indexOf(vague), 1);
  }
  const items = all.map((p) => {
    const name = title(nameOf(p.c));
    if (!p.dent) return { component: name, work: `${name} damage`, available: false };
    const rate = PRICES.rates[p.serious || p.paint ? 'panel_dent_paint' : 'minor_dent'];
    return { component: name, work: `${name} dent`, rate: rate.work, available: true, min: rate.min, max: rate.max, openEnded: rate.openEnded };
  });
  for (const label of others.values()) items.push({ component: label, work: label, available: false });
  return items;
}

module.exports = { buildRepairs, isDent, componentOf, source: PRICES.source };

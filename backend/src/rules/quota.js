// Month key in Pakistan time (open item in the SRS: quota resets on the 1st, Pakistan time).
const fmt = new Intl.DateTimeFormat('en-CA', { timeZone: 'Asia/Karachi', year: 'numeric', month: '2-digit' });

function monthKey(date = new Date()) {
  const p = Object.fromEntries(fmt.formatToParts(date).map((x) => [x.type, x.value]));
  return `${p.year}-${p.month}`;
}

module.exports = { monthKey };

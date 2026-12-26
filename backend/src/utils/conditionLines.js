// Picks the parts of an ad that talk about the car's condition, in the seller's own words.
const CONDITION = /\b(engine|dent\w*|scratch\w*|paint\w*|repaint\w*|shower\w*|genuine|condition|accident\w*|tyres?|tires?|seats?|interior|suspension|gear\s?box|a\/?c|brakes?|touch(ing|-up)?s?|rust|body|bumper|door|glass|leak\w*|work|damage\w*|original)\b/i;

function conditionLines(text) {
  return String(text)
    .split(/\r?\n|[;•|]|[.!,](?!\d)/)
    .map((s) => s.trim())
    .filter((s) => s && CONDITION.test(s))
    .join(', ')
    .slice(0, 1000);
}

module.exports = { conditionLines };

const User = require('../models/User');

// Reserve one check BEFORE the work (atomic, so two parallel requests cannot both use the last check).
// If the analysis fails we refund it (FR-06).
async function reserve(userId, monthKeyNow) {
  await User.updateOne(
    { _id: userId, 'quota.month': { $ne: monthKeyNow } },
    { $set: { 'quota.month': monthKeyNow, 'quota.used': 0 } } // FR-04: reset on the 1st
  );
  const u = await User.findOneAndUpdate(
    { _id: userId, $expr: { $lt: ['$quota.used', '$quota.limit'] } },
    { $inc: { 'quota.used': 1 } },
    { new: true }
  );
  return !!u;
}

async function refund(userId) {
  await User.updateOne({ _id: userId, 'quota.used': { $gt: 0 } }, { $inc: { 'quota.used': -1 } });
}

module.exports = { reserve, refund };

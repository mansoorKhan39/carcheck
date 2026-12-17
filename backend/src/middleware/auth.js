const jwt = require('jsonwebtoken');
const User = require('../models/User');

// NFR-10: JWT bearer auth. On 401 the Flutter app goes back to login.
module.exports = async function auth(req, res, next) {
  try {
    const header = req.headers.authorization || '';
    const token = header.startsWith('Bearer ') ? header.slice(7) : null;
    if (!token) return res.status(401).json({ error: 'UNAUTHORIZED' });
    const payload = jwt.verify(token, process.env.JWT_SECRET);
    const user = await User.findById(payload.sub);
    if (!user) return res.status(401).json({ error: 'UNAUTHORIZED' });
    req.user = user;
    next();
  } catch (e) {
    res.status(401).json({ error: 'UNAUTHORIZED' });
  }
};

const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const { z } = require('zod');
const User = require('../models/User');

const registerSchema = z.object({
  email: z.string().email(),
  password: z.string().min(8).max(100),
  name: z.string().max(80).optional(),
});
const loginSchema = registerSchema.pick({ email: true, password: true });

const sign = (user) =>
  jwt.sign({ sub: user._id.toString() }, process.env.JWT_SECRET, { expiresIn: '7d' });

const publicUser = (u) => ({
  id: u._id, email: u.email, name: u.name, role: u.role,
  language: u.language, plan: u.plan, quota: u.quota,
});

// FR-01
exports.register = async (req, res) => {
  const { email, password, name } = registerSchema.parse(req.body);
  if (await User.findOne({ email: email.toLowerCase() })) {
    return res.status(409).json({ error: 'EMAIL_TAKEN' });
  }
  const passwordHash = await bcrypt.hash(password, 10);
  const user = await User.create({ email, passwordHash, name });
  res.status(201).json({ token: sign(user), user: publicUser(user) });
};

// FR-02
exports.login = async (req, res) => {
  const { email, password } = loginSchema.parse(req.body);
  const user = await User.findOne({ email: email.toLowerCase() });
  const ok = user && (await bcrypt.compare(password, user.passwordHash));
  if (!ok) return res.status(401).json({ error: 'INVALID_CREDENTIALS' });
  res.json({ token: sign(user), user: publicUser(user) });
};

exports.me = async (req, res) => {
  res.json({ user: publicUser(req.user) });
};

// FR-07 / NFR-22: delete the account and everything linked to it.
const Report = require('../models/Report');
const Subscription = require('../models/Subscription');
const { deleteReportData } = require('../services/cleanup');

exports.deleteAccount = async (req, res) => {
  const { password } = z.object({ password: z.string().min(1) }).parse(req.body);
  if (!(await bcrypt.compare(password, req.user.passwordHash))) {
    return res.status(401).json({ error: 'INVALID_CREDENTIALS' });
  }
  const ids = await Report.find({ userId: req.user._id }).distinct('_id');
  await deleteReportData(ids);
  await Report.deleteMany({ userId: req.user._id });
  await Subscription.deleteMany({ userId: req.user._id });
  await req.user.deleteOne();
  res.json({ deleted: true });
};

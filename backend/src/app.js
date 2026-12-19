const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const rateLimit = require('express-rate-limit');
const connectDB = require('./config/db');
const { notFound, errorHandler } = require('./middleware/error');
const requestLog = require('./middleware/requestLog');

const app = express();
app.set('trust proxy', 1); // behind Vercel's proxy

app.use(requestLog); // shows every request in the server window (also in Vercel logs)

app.use(helmet());
app.use(cors());
const smallJson = express.json({ limit: '200kb' }); // NFR-12: size limits
// photo uploads (base64) get their own, larger limit on that one route
app.use((req, res, next) => (/\/reports\/[^/]+\/(photos|video|xray)$/.test(req.path) ? next() : smallJson(req, res, next)));
app.use(rateLimit({ windowMs: 60 * 1000, max: 120 })); // NFR-12: rate limiting

// Works even without DB (useful to test the Vercel deploy first)
app.get('/', (req, res) => res.json({ name: 'CarCheck PK API', status: 'ok' }));

// Connect to MongoDB before every /api/v1 request (cached, so it is cheap)
app.use('/api/v1', async (req, res, next) => {
  try {
    await connectDB();
    next();
  } catch (e) {
    next(e);
  }
});

app.get('/api/v1/health', (req, res) => res.json({ status: 'ok', db: 'connected' }));
app.use('/api/v1/auth', require('./routes/auth.routes'));
app.use('/api/v1/listings', require('./routes/listing.routes'));
app.use('/api/v1/reports', require('./routes/report.routes'));

app.use(notFound);
app.use(errorHandler);

module.exports = app;

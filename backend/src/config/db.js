const mongoose = require('mongoose');
const User = require('../models/User');

// Serverless functions start many times; cache the connection so we
// do not open a new MongoDB connection on every request.
let cached = global._mongoose;
if (!cached) cached = global._mongoose = { conn: null, promise: null };

async function connectDB() {
  if (cached.conn) return cached.conn;
  if (!process.env.MONGODB_URI) throw new Error('MONGODB_URI is not set');
  if (!cached.promise) {
    cached.promise = mongoose
      .connect(process.env.MONGODB_URI, { bufferCommands: false })
      .then((m) => m);
  }
  try {
    cached.conn = await cached.promise;
    // Drop old unique indexes left in the users collection by earlier versions of the project
    // (they make sign-up fail with error 11000 even for a new email).
    await User.syncIndexes().catch((e) => console.warn('index sync skipped:', e.message));
  } catch (e) {
    cached.promise = null;
    throw e;
  }
  return cached.conn;
}

module.exports = connectDB;

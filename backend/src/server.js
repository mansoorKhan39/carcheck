// Local development only (npm run dev). Vercel does not use this file.
require('dotenv').config();
require('./config/dns-fix');
const app = require('./app');
const port = process.env.PORT || 4000;
app.listen(port, () => console.log(`CarCheck API running on http://localhost:${port}`));

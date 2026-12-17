const path = require('path');
const { createRegistry } = require('./registry');
module.exports = { registry: createRegistry(path.join(__dirname, 'tools')) };

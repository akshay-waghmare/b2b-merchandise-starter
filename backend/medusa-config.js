// JS wrapper to load the TypeScript Medusa config when a JS file is expected (e.g., CLI in Docker)
// Requires ts-node, which is present in devDependencies and installed in the image.
require('ts-node/register')
module.exports = require('./medusa-config.ts')

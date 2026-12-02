const fs = require('fs');
const path = require('path');

try {
  const configPath = path.join(process.env.HOME, '.config', 'configstore', 'firebase-tools.json');
  const data = JSON.parse(fs.readFileSync(configPath, 'utf8'));
  console.log("Tokens structure:");
  console.log(JSON.stringify(data.tokens, null, 2).substring(0, 500));
} catch (e) {
  console.error(e);
}

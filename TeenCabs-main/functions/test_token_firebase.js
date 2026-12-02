const fs = require('fs');
const path = require('path');

try {
  const configPath = path.join(process.env.HOME, '.config', 'configstore', 'firebase-tools.json');
  console.log(`Checking path: ${configPath}`);
  if (fs.existsSync(configPath)) {
    const data = JSON.parse(fs.readFileSync(configPath, 'utf8'));
    console.log("Found keys:", Object.keys(data));
    if (data.tokens) {
      console.log("Tokens found in firebase-tools.json.");
      // Let's list some properties of tokens to see if we can get it
      console.log(JSON.stringify(Object.keys(data.tokens)));
    }
  } else {
    console.log("Config store file not found.");
  }
} catch (e) {
  console.error("Error reading config store:", e);
}

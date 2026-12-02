const fs = require('fs');
const path = require('path');
const https = require('https');

function getAccessToken() {
  const configPath = path.join(process.env.HOME, '.config', 'configstore', 'firebase-tools.json');
  if (fs.existsSync(configPath)) {
    const data = JSON.parse(fs.readFileSync(configPath, 'utf8'));
    return data.tokens.access_token;
  }
  throw new Error("firebase-tools.json not found");
}

function makeRequest(url, token) {
  return new Promise((resolve, reject) => {
    const options = {
      headers: {
        'Authorization': `Bearer ${token}`
      }
    };
    https.get(url, options, (res) => {
      let body = '';
      res.on('data', chunk => body += chunk);
      res.on('end', () => {
        if (res.statusCode >= 200 && res.statusCode < 300) {
          resolve(JSON.parse(body));
        } else {
          reject(new Error(`Status ${res.statusCode}: ${body}`));
        }
      });
    }).on('error', reject);
  });
}

async function run() {
  const token = getAccessToken();
  console.log("Access Token obtained.");
  
  const url = 'https://firestore.googleapis.com/v1/projects/teencabs/databases/(default)/documents/buddy_profiles';
  const data = await makeRequest(url, token);
  console.log("Buddies list:");
  console.log(JSON.stringify(data, null, 2));
}

run().catch(console.error);

/* eslint-disable no-undef */
const https = require('https');
const { fetchSecretFromFwSS } = require('./common-helpers');

// Function to fetch the service account token
const _getServiceAccountToken = () => {
  return fetchSecretFromFwSS('fw-ai-staging/sa-ui-freshservice-cloudverse');
};

// Function to construct the options for the HTTPS request
const _constructOptions = (data, ServiceAccountToken) => {
  return {
    hostname: 'cloudverse.freshworkscorp.com',
    port: 443,
    path: '/api/v1/chat/completions',
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'Authorization': `Bearer ${ServiceAccountToken}`,
      'Content-Length': Buffer.byteLength(data)
    },
    agent: new https.Agent()
  };
};

// Function to perform the actual API request
const _performApiRequest = (options, data) => {
  return new Promise((resolve, reject) => {
    const req = https.request(options, (res) => {
      let responseData = '';

      res.on('data', (chunk) => {
        responseData += chunk;
      });

      res.on('end', () => {
        if (res.statusCode >= 200 && res.statusCode < 300) {
          resolve(JSON.parse(responseData));
        } else {
          reject(new Error(`Request failed with status code ${res.statusCode}: ${responseData}`));
        }
      });
    });

    req.on('error', (e) => {
      reject(e);
    });

    req.write(data);
    req.end();
  });
};

// Main function to make the API request
const makeApiRequest = (data) => {
  const ServiceAccountToken = _getServiceAccountToken();
  const options = _constructOptions(data, ServiceAccountToken);
  return _performApiRequest(options, data);
};

// Function to add a message to the chat payload
const addMessageToChatPayload = (data, message, role='user') => {
  data.messages.push({
    content: message,
    role
  });
}

module.exports = {
  makeApiRequest,
  addMessageToChatPayload
};
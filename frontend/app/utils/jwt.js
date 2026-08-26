import importCryptoJs from 'freshservice/utils/dynamic-auto-imports/crypto-js';

// import crypjs plugins
let Utf8, Base64;
importCryptoJs().then(({ base64, utf8 }) => {
	Base64 = base64;
	Utf8 = utf8;
});

/**
 * @description
 * Generate JWT using cryto-js
 *
 * @method JWT
 * @param {object} payload
 * @param {string} algorithm
 * @return {string} generated JWT
 *
 */
const JWT = (payload, alg = 'HS256') => {
	// set algorithm & stringify header > encode
	const stringifiedHeader = Utf8.parse(JSON.stringify({ alg, 'typ': 'JWT' }));
	const encodedHeader = Base64.stringify(stringifiedHeader);

	// encode payload
	const stringifiedPayload = Utf8.parse(JSON.stringify(payload));
	const encodedPayload = Base64.stringify(stringifiedPayload);

	return `${encodedHeader}.${encodedPayload}`;
};

export {
	JWT
};

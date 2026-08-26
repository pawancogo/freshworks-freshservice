/**
 * Builds a JWT-shaped string: base64(JSON header).base64(JSON payload) using using fsCryptoJS
 *
 * @param {string} alg - e.g. 'HS256'
 * @param {string} typ - e.g. 'JWT'
 * @param {Object} payload - plain object; serialized with JSON.stringify
 * @returns {string|null}
 */
(function (global) {
	global.portalUtils = global.portalUtils || {};
	/**
	 * @param {string} alg
	 * @param {string} typ
	 * @param {Object} payload
	 * @returns {string|null}
	 */
	global.portalUtils.encodeAsJwt = function (payload, alg, typ) {
		var fsCryptoJS = global.fsCryptoJS;
		var Utf8 = fsCryptoJS && fsCryptoJS.enc && fsCryptoJS.enc.Utf8;
		var Base64 = fsCryptoJS && fsCryptoJS.enc && fsCryptoJS.enc.Base64;

		if (!Utf8 || !Base64 || payload == null || typeof payload !== 'object') {
		return null;
		}

		alg = alg || 'HS256';
		typ = typ || 'JWT';

		// parse header and payload to utf8
		var utf8Header = Utf8.parse(JSON.stringify({ alg, typ }));
		var utf8Payload = Utf8.parse(JSON.stringify(payload));

		// encode header and payload to base64
		var base64Header = Base64.stringify(utf8Header);
		var base64Payload = Base64.stringify(utf8Payload);

		// return jwt token
		return `${base64Header}.${base64Payload}`;
	};
  })(window);

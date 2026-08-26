import moment from 'moment';

/**
 * we are adding a safe fallback value, if the lastModified is negative
 * REF - FS-250779
 * @param {number} lastModified
 * @returns {number} - Returns the last modified time of the file.
 */
const getLastFileModifiedTime = (lastModified) => {
	if (lastModified > 0) {
		return parseInt(lastModified, 10) / 1000;
	}
	return moment.utc().unix() + moment.utc().milliseconds() / 1000;
}

const escapePlaceholders = function(str = '') {
	return str.replace(/{/g, '&#123;').replace(/}/g, '&#125;');
}

const unescapePlaceholders = function(str = '') {
	return str.replace(/&#123;/g, '{').replace(/&#125;/g, '}');
}

/**
 * This util escapes the special characters in the named arguments before passing them to the translation function,
 * and then unescapes the special characters in the translated string. This prevents issues with special characters
 * in dynamic values used in translations.
 *
 * @param {object} intl - intl service
 * @param {string} key - The translation key
 * @param {object} [namedArgs={}] - Named args like `{ name: "John" }`
 * @returns {string}
 * 
 * @example
 * translateSafeArgs(this.intl, 'fs.greeting.message', { name: 'John {ray}' });
 * Returns: "Hello, John {ray}"
 */
const translateSafeArgs = function(intl, key, namedArgs = {}) {
	const safeArgs = {};

	for (let [k, v] of Object.entries(namedArgs)) {
		safeArgs[k] = typeof v === 'string' ? escapePlaceholders(v) : v;
	}

	const translated = intl.t(key, safeArgs);
	return unescapePlaceholders(translated);
}


export { getLastFileModifiedTime, translateSafeArgs };

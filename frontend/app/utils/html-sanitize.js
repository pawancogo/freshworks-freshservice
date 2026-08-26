/*
* This function is used to sanitize the HTML content.
* @param {string} string - The string to be sanitized.
* @param {object} config - The configuration object.
* @param {boolean} config.noTags - If true, all tags will be removed.
* @returns {string} - The sanitized string.

* @example
* htmlSanitize('<img src='x' onerror=alert('1');>'); // '<img src="x">'
* htmlSanitize('<img src='x' onerror=alert('1');>', { noTags: true }); // ''
*
*/
import DOMPurify from 'dompurify';

export default function htmlSanitize(string, config = {}) {
	if(config.noTags) {
		return DOMPurify.sanitize(string, { ALLOWED_TAGS: [], IN_PLACE: true });
	} else {
		return DOMPurify.sanitize(string, { FORBID_ATTR: ['style'], IN_PLACE: true });
	}
}

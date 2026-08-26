// This logic is used in public/javascripts/itil/itil-utils.js too to keep consistency
export default function hashCode(str) {
	let hash = 0;
	if (str.length === 0) {
		return hash;
	}
	for (let i = 0; i < str.length; i++) {
		let character = str.charCodeAt(i);
		// Left Shift Operation
		hash = ((hash << 5) - hash) + character;
		// Bitwise AND Operation
		hash = hash & hash;
	}
	hash = (hash < 0) ? (-1 * hash) : hash;
	return hash;
}

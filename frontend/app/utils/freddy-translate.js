const TRANSLATE_DELIMITER = '<sep>'

/**
 * Safely strips non-breaking spaces (&nbsp;) from a given text input.
 * - If the input is not a string, it returns an empty string to avoid runtime errors.
 * - Removes all occurrences of `&nbsp;`.
 *
 * @param {string} text - The input string to clean.
 * @returns {string} - A sanitized and trimmed string.
 */

const stripNbsp = (text) => {
	if (typeof text !== 'string') return '';
	return text
		.replace(/&nbsp;/g, '') 
}


/**
 * Cleans an array of text strings and joins them using a predefined delimiter.
 * - If the input is not an array, it returns an array with a single empty string.
 * - Each element is cleaned using `stripNbsp`.
 * - The cleaned texts are then joined using `TRANSLATE_DELIMITER`.
 *
 * @param {string[]} texts - Array of raw text strings to process.
 * @returns {string[]} - An array with a single string: the joined and cleaned result.
 */

const joinFreddyTranslationsOutput = (texts) => {
	if (!Array.isArray(texts)) return [''];

	const cleanedAndJoinedText = texts.map(stripNbsp).join(TRANSLATE_DELIMITER); // Clean each text entry and join with delimiter

	return [cleanedAndJoinedText];
}

/**
 * splitFreddyTranslatedString- convert a given Strings into the array of Strings;
 * Takes a Strings as params split it with the predefined delimiter and returns an array of Strings
 * If the arguments passed to the splitFreddyTranslatedString is not a String it will return a empty []
 * @param {String} translatedString - String joined with the predefined delimiter;
 * @returns {String[]} - An Array of strings;
 */

const splitFreddyTranslatedString = (translatedString) => {
  if (typeof translatedString !== 'string') return [];
  return translatedString.split(TRANSLATE_DELIMITER);
}

export {TRANSLATE_DELIMITER, stripNbsp, joinFreddyTranslationsOutput, splitFreddyTranslatedString };
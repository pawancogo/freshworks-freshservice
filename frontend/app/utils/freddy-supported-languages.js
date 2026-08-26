import { LANGUAGES } from 'freshservice/constants/common/languages';
import { setProperties } from '@ember/object';

/**
 * Used to fetch user's languages list. Used in writing assistant for auto translation & in languages list dropdown in copilot island
 * We used to support only English + Tier 1, now Freddy supports all tier languages
 */
const getFreddyLanguages = (currentUser, currentAccount) => {
	let accLanguages = [
		...new Set([currentUser.language, ...currentAccount.secondaryLanguages, currentAccount.language]),
	]; //primary + secondary + english(default)

	let result = LANGUAGES.reduce((acc, language) => {
		if (accLanguages.includes(language.code)) {
			acc.push(mapper(language));
		}

		return acc;
	}, []).sort((lang1, lang2) => lang1.label.localeCompare(lang2.label));
	return result;
};

/** Util: Set language object in label, code format */
const mapper = (language) => {
	setProperties(language, { label: language.name, code: language.code });
	return language;
};

export { getFreddyLanguages };

import { setupIntl } from 'ember-intl/test-support';
import { translationsData } from 'freshservice/mirage/constants/translations';
import { setupKbase } from 'freshservice/tests/lib/test-helpers/setup-kbase';

import { missingMessage } from 'ember-intl/test-support/-private/serialize-translation'

const LOCALE_GLOBALS_KEYS = ['SupportEmail'];

/**
 * Overriding missingMessage for intl to exclude LOCALE_GLOBALS
 */
function missingMessageWithoutLocaleGlobals(key, _locales, options) {
	LOCALE_GLOBALS_KEYS.forEach(key => delete options[key]);
	return missingMessage.apply(this, arguments);
}

const setupTranslations = (hooks, translations = translationsData, locale = 'en') => {
	// kbase is a dependency of intl, to support LOCALE_GLOBALS
	setupKbase((k) => k, (k) => k);
	setupIntl(hooks, locale, translations, {
		missingMessage: missingMessageWithoutLocaleGlobals
	});
};

export { setupTranslations };

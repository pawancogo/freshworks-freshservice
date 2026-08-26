/* jshint node:true */

const FALLBACK_LOCALE = "en";

module.exports = function (environment) {
	const isTestEnv = environment === 'test';
	return {
		/**
		 * Merges the fallback locale's translations into all other locales as a
		 * build-time fallback strategy.
		 *
		 * This will **not** prevent missing translation warnings or errors from occurring.
		 * It's meant as safety net when warnings are enabled.
		 * When enabled along with `errorOnMissingTranslations` any fallback attempts will result in an error.
		 *
		 * @property fallbackLocale
		 * @type {String?}
		 * @default "null"
		 */
		fallbackLocale: FALLBACK_LOCALE,

		/**
		 * Path where translations are stored.  This is relative to the project root.
		 * For example, if your translations are an npm dependency, set this to:
		 *`'./node_modules/path/to/translations'`
		 *
		 * @property inputPath
		 * @type {String}
		 * @default "'translations'"
		 */
		inputPath: isTestEnv ? 'dummyPath' : 'translations', // To avoid building of all translations in test environment pointing to dummy path

		/**
		 * Prevents the translations from being bundled with the application code.
		 * This enables asynchronously loading the translations for the active locale
		 * by fetching them from the asset folder of the build.
		 *
		 * See: https://ember-intl.github.io/ember-intl/docs/guide/asynchronously-loading-translations
		 *
		 * @property publicOnly
		 * @type {Boolean}
		 * @default "false"
		 */
		publicOnly: isTestEnv ? false : true,

		/**
		 * Add the subdirectories of the translations as a namespace for all keys.
		 *
		 * @property wrapTranslationsWithNamespace
		 * @type {Boolean}
		 * @default "false"
		 */
		wrapTranslationsWithNamespace: false,

		/**
		 * Cause a build error if ICU argument mismatches are detected between translations
		 * with the same key across all locales.
		 *
		 * @property errorOnNamedArgumentMismatch
		 * @type {Boolean}
		 * @default "false"
		 */
		errorOnNamedArgumentMismatch: false,

		/**
		 * Cause a build error if missing translations are detected.
		 *
		 * See https://ember-intl.github.io/ember-intl/docs/guide/missing-translations#throwing-a-build-error-on-missing-required-translation
		 *
		 * @property errorOnMissingTranslations
		 * @type {Boolean}
		 * @default "false"
		 */
		errorOnMissingTranslations: false,

		/**
		 * removes empty translations from the build output.
		 *
		 * @property stripEmptyTranslations
		 * @type {Boolean}
		 * @default "false"
		 */
		stripEmptyTranslations: false,

		/**
		 * A function that is called whenever any translation key, from any locale, is missing at build time.
		 *
		 * See https://ember-intl.github.io/ember-intl/docs/guide/missing-translations#requiring-translations
		 *
		 * @property requiresTranslation
		 * @type {Function}
		 * @default "function(key,locale) { return true }"
		 */
		requiresTranslation(key, locale) {
			// Disable this check to view all missing key errors for all locales
			if (locale !== "en") {
				return false;
			}
			return true;
		},
	};
};

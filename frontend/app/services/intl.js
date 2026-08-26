import IntlService from "ember-intl/services/intl";
import fetch from "fetch";
import { openUrl } from 'freshservice/utils/common';
import { capitalize } from '@ember/string';
import { pluralize } from 'ember-inflector';
import { inject as service } from "@ember/service";
import { typeOf, isEmpty } from "@ember/utils";
import { reads } from "macro-decorators";

import { regExpMatchAll } from "freshservice/utils/common";
import { LANGUAGE_TRANSLATIONS_FILE_PATHS } from "freshservice/constants/locales"

import ENV from "freshservice/config/environment";

const IS_NON_PROD_ENV = (ENV.buildEnvironment !== "production");
const LOCALE_GLOBALS = {
	// eslint-disable-next-line no-undef
	SupportEmail: Support.email()
}

// Module name customization regex (pirate language)
const MODULE_NAME_REGEX = new RegExp(/{([\w]*)}/, "g"); // '{Ticket}' description

/**
 * class _TranslationsLoader
 *
 * @description Responsible for loading locale-specific translation files into intl
 */
class _TranslationsLoader extends IntlService {

	// Translation file loader
	async loadTranslations(currentLocale) {
		const fileName = LANGUAGE_TRANSLATIONS_FILE_PATHS[currentLocale];

		let response = await fetch(fileName);

		if (!response.ok) {
			const message = `Error fetching '${fileName}.json' file :: ${response.status} :: ${response.statusText}`;
			/* eslint-disable no-console */
			console.error(message);
			return {};
		} else {
			let translations = await response.json();
			let overrides = translations.overrides || {};
			delete translations.overrides;

			this.addTranslations(currentLocale, translations);
			this.setLocale(currentLocale);
			return overrides;
		}
	}
}

/**
 * class _CustomTranslationOverride
 *
 * @description
 * - Responsible for supporting custom module name translation by overriding intl translate method.
 * - Contains environment based error handling mechanisms.
 * @extends _TranslationsLoader
 */
class _CustomTranslationOverride extends _TranslationsLoader {
	@service currentAccount;
	@reads("currentAccount.customTranslations") customTranslations;

	isSafeString(_value) {
		return typeOf(_value) === "object" && _value.constructor.name === "SafeString";
	}

	// Overriding IntlService's 'translate' method to support custom module name translations
	t(key, options = {}) {
		let value;

		try {
			// Extend options with locale globals
			options = { ...LOCALE_GLOBALS, ...options };
			value = super.t(key, options);
		} catch (e) {
			/**
			 * Dev/Staging : Hits 500 error on missing placeholder translations.
			 * Production : Without page break, it consumes translations from en.json and displays.
			 */
			if (IS_NON_PROD_ENV) {
				/* eslint-disable no-console */
				console.error(`❌ Translation of key:'${key}' in the current locale failed with error`, e);
				openUrl('500.html');
				return;
			}

			// Fallback to 'en'
			const fallbackOptions = { ...options, locale: 'en' };
			value = super.t(key, fallbackOptions)
		}

		let isString = (_value) => typeOf(_value) === "string";

		let rawStr =
			isString(value)
				? value 																// Plain string case
				: (this.isSafeString(value) 						// HTML SafeString case (htmlSafe=true)
					? value.string
					: value.join("")); 										// Array params case

		let moduleNameMatches = regExpMatchAll(rawStr, MODULE_NAME_REGEX);

		if (moduleNameMatches.length > 0) {
			let customModuleNames = this.customTranslations?.["module_names"] || {};

			moduleNameMatches.forEach((match) => {
				let [pattern, name] = match; // [ "{Tickets}", "Tickets" ]
				
				// introduced to avoid translation of empty value
				// note: ideally pirate lang tranlations should be done first, followed by regular translations 
				if (isEmpty(name)) {
					return;
				}

				const customModuleName = customModuleNames[name];

				/**
				 *  Dev/Staging : Hits 500 error on no match in custom_translations object.
				 *  Production : Without page break, it fallbacks to returning the same key.
				 */
				if (!customModuleName && IS_NON_PROD_ENV) {
					/* eslint-disable no-console */
					console.error(`❌ Given module name:'${name}' in key:'${key}' was not found in custom_translations object !`);
					openUrl('500.html');
					return true;
				}

				let fallback = name.replaceAll('_', ' '); // Fallback: Return same name
				let newValue = customModuleName || fallback;

				rawStr = rawStr.replace(new RegExp(pattern), newValue);
			});
		}

		if (this.isSafeString(value)) {
			value.string = rawStr;
		} else {
			value = rawStr;
		}

		return value;
	}
}

/**
 * class _TestLangOverride
 * @extends _CustomTranslationOverride
 */
class _TestLangOverride extends _CustomTranslationOverride {

	/**
	 * To enable, set the backend redis-flag or browser localstorage-flag (which has to be set manually when necessary)
	 */
	get _isTestLangEnabled() {
		return window.TEST_LANGUAGE_ENABLER ||
			JSON.parse(window.localStorage.getItem("EMBER_TEST_LANGUAGE_ENABLER"));
	}

	/**
	 * Adds test suffix character for testing
	 * @param {*} value
	 * @returns test char suffixed string
	 */
	_postProcess(value) {
		const process = (str) => (this._isTestLangEnabled ? `${str}$$$$` : str);

		if (this.isSafeString(value)) {
			value.string = process(value.string);
			return value;
		} else {
			return process(value);
		}
	}

	_translate() {
		let translatedValue = super.t.apply(this, arguments);

		if (IS_NON_PROD_ENV) {
			return this._postProcess(translatedValue);
		}

		return translatedValue;
	}

	t(/*key, options*/) {
		return this._translate.apply(this, arguments);
	}

}


const PARENT = IS_NON_PROD_ENV ? _TestLangOverride : _CustomTranslationOverride;

/**
 * class CustomIntlService
 *
 * @description Responsible for customizing the main intl's translate method
 * @extends PARENT (Env based parent class)
 *
 * Inheritance hierarchy: IntlService <-- _TranslationsLoader <-- _CustomTranslationOverride <-- (_TestLangOverride) <-- CustomIntlService
 */
class CustomIntlService extends PARENT {
	/**
	 * Global method used in all components for translation
	 *
	 * @public
	 * @param {String} key
	 * @param {Object} options
	 * @returns Translated string
	 */
	t(/*key, options*/) {
		return super.t.apply(this, arguments);
	}

	/**
	 * Module name translator util with support for Custom translations
	 *
	 * @public
	 * @param {String} name Module name
	 * @param {Object} hash Options hash {capital: boolean ,plural: boolean}
	 * @returns Translated module name string
	 * @example intl.moduleName('ticket', {capital: true, plural: true}) --> "Tickets"
	 */
	moduleName(name, hash={}) {
		let key = name;
		let { capital=false, plural=false } = hash;

		if(capital && plural) {
			key = pluralize(capitalize(name));
		} else if(capital && !plural) {
			key = capitalize(name);
		} else if(!capital && plural) {
			key = pluralize(name);
		}

		return this.t(`fs.modules.${key}`);
	}
}

export default CustomIntlService;

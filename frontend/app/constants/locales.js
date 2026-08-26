import ENV from "freshservice/config/environment";
import TimeUtil from "freshservice/utils/time-util";
import { localeMap } from "freshservice/constants/date-time";
import { invertObject } from "freshservice/utils/common";

// Get all moment locales from the config
// and convert into actual locales (equivalent to I18n gem's available_locales())
const momentLocales = ENV.moment.includeLocales;
const invertedMomentLocales = invertObject(localeMap);
const allLocales = momentLocales.map((locale) => {
	return TimeUtil.getActualTimeLocales(invertedMomentLocales, locale);
});

// (as of 12-Aug-2021)
// [
// 	"ar", "ca", "cs", "cy-GB", "da", "de", "en", "es", "es-LA", "et", "fi", "fr", "he",
// 	"hr", "hu", "id", "it", "ja-JP", "ko", "lv-LV", "nb-NO", "nl", "pl", "pt-BR", "pt-PT",
// 	"ro", "ru-RU", "sk", "sl", "sv-SE", "th", "tr", "uk", "vi", "zh-CN", "zh-TW"
// ]

const LOCALE_MAPPING = {
	'ar': 'ar',
	'ca': 'ca',
	'cs': 'cs',
	'da': 'da',
	'de': 'de',
	'en': 'en',
	'es': 'es',
	'et': 'et',
	'fi': 'fi',
	'fr': 'fr',
	'he': 'he',
	'hr': 'hr',
	'hu': 'hu',
	'id': 'id',
	'it': 'it',
	'ko': 'ko',
	'nl': 'nl',
	'pl': 'pl',
	'ro': 'ro',
	'sk': 'sk',
	'sl': 'sl',
	'th': 'th',
	'tr': 'tr',
	'uk': 'uk',
	'vi': 'vi',
	'zh-cn': 'zh-CN',
	'zh-tw': 'zh-TW',
	'ja-jp': 'ja-JP',
	'lv-lv': 'lv-LV',
	'nb-no': 'nb-NO',
	'pt-br': 'pt-BR',
	'pt-pt': 'pt-PT',
	'ru-ru': 'ru-RU',
	'es-la': 'es-LA',
	'sv-se': 'sv-SE',
	'cy-gb': 'cy-GB',
	'alpha': 'alpha'
}

// if adding a new language file you will have to add it here also.
const LANGUAGE_TRANSLATIONS_FILE_PATHS = {
	"ar": '/a/translations/ar.json',
	"ca": '/a/translations/ca.json',
	"cs": '/a/translations/cs.json',
	"cy-gb": '/a/translations/cy-gb.json',
	"da": '/a/translations/da.json',
	"de": '/a/translations/de.json',
	"en": '/a/translations/en.json',
	"es": '/a/translations/es.json',
	"es-la": '/a/translations/es-la.json',
	"et": '/a/translations/et.json',
	"fi": '/a/translations/fi.json',
	"fr": '/a/translations/fr.json',
	"he": '/a/translations/he.json',
	"hr": '/a/translations/hr.json',
	"hu": '/a/translations/hu.json',
	"id": '/a/translations/id.json',
	"it": '/a/translations/it.json',
	"ja-jp": '/a/translations/ja-jp.json',
	"ko": '/a/translations/ko.json',
	"lv-lv": '/a/translations/lv-lv.json',
	"nb-no": '/a/translations/nb-no.json',
	"nl": '/a/translations/nl.json',
	"pl": '/a/translations/pl.json',
	"pt-br": '/a/translations/pt-br.json',
	"pt-pt": '/a/translations/pt-pt.json',
	"ro": '/a/translations/ro.json',
	"ru-ru": '/a/translations/ru-ru.json',
	"sk": '/a/translations/sk.json',
	"sl": '/a/translations/sl.json',
	"sv-se": '/a/translations/sv-se.json',
	"th": '/a/translations/th.json',
	"tr": '/a/translations/tr.json',
	"uk": '/a/translations/uk.json',
	"vi": '/a/translations/vi.json',
	"zh-cn": '/a/translations/zh-cn.json',
	"zh-tw": '/a/translations/zh-tw.json',
	"alpha": '/a/translations/alpha.json'
}

export {
	allLocales as ALL_SUPPORTED_LOCALES,
	LANGUAGE_TRANSLATIONS_FILE_PATHS,
	LOCALE_MAPPING
};

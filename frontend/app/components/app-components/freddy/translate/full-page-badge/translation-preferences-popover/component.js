import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { cached } from '@glimmer/tracking';
import { isPresent } from '@ember/utils';
import { LANGUAGES } from 'freshservice/constants/common/languages';

export const UNDETECTED_LANGUAGE_CODE = '__undetected__';

export default class FreddyTranslationPreferencesComponent extends Component {
	@service intl;
	@service currentUser;

	// Undetected: placeholder first. Otherwise Freddy ticketLang on top (reply editor pattern), then the rest.
	@cached
	get translationLanguages() {
		if (this.args.isLanguageUndetected) {
			return [
				{ code: UNDETECTED_LANGUAGE_CODE, name: '--', isPlaceholder: true },
				...LANGUAGES
			];
		}

		const detectedCode = this.args.detectedLanguageCode?.toLowerCase();
		const detectedEntry = LANGUAGES.find((l) => l.code.toLowerCase() === detectedCode);

		if (!detectedEntry) {
			return LANGUAGES;
		}

		const remainingLanguages = LANGUAGES.filter((l) => l.code.toLowerCase() !== detectedCode);

		return [
			{
				...detectedEntry,
				name: this.intl.t('fs.tickets.conversations.translation_language_detected', {
					name: detectedEntry.name
				})
			},
			...remainingLanguages
		];
	}

	// Used to highlight the selected language in the dropdown with a checkmark.
	get selectedListCode() {
		return this.args.isLanguageUndetected
			? UNDETECTED_LANGUAGE_CODE
			: this.args.fromLanguageCode;
	}

	// Trigger suffix when effective from is still Freddy's detected ticketLang.
	@cached
	get showDetectedLabelOnTrigger() {
		if (this.args.isLanguageUndetected) {
			return false;
		}

		const detected = this.args.detectedLanguageCode;
		const from = this.args.fromLanguageCode;

		return (
			isPresent(detected) &&
			isPresent(from) &&
			from.toLowerCase() === detected.toLowerCase()
		);
	}

	@action
	onLanguageSelect(lang, dropdown) {
		if (lang.code === UNDETECTED_LANGUAGE_CODE) {
			return;
		}

		dropdown?.actions?.close();
		this.args.onLanguageSelect?.(lang, dropdown);
	}
}

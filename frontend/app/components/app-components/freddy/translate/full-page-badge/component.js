import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { next } from '@ember/runloop';
import { isPresent } from '@ember/utils';
import { LANGUAGES } from 'freshservice/constants/common/languages';
import { getLanguageNameByCode } from 'freshservice/utils/common';

const DETECT_CONTENT = {
	ticket: ['subject', 'descriptionText']
}

const MAX_DETECT_TEXT_LENGTH = 1000;
const MIN_TRANSLATE_ELEMENTS_TO_DISPLAY_BTN = 3;

export default class FreddyTranslateBadgeComponent extends Component {
	@service intl;
	@service('freddy.translations') freddyTranslations;
	@service currentUser;
	@service currentAccount;
	@service router;
	@service('freddy.addon') freddyAddons;
	@service flashMessages;

	@tracked canShowTranlateBtn = false;

	get model() {
		return this.args.model;
	}

	get isTranslationImprovedUXEnabled() {
		return this.currentAccount.isTranslationImprovedUXEnabled;
	}

	get liveTranslateOn() {
		return this.freddyTranslations.liveTranslateOn;
	}

	get translateBtnText() {
		return this.intl.t(`fs.freddy_translate.${this.liveTranslateOn ? 'show_original' : 'translate'}`);
	}

	get isTranslationInProgress() {
		return this.args.isTranslationInProgress;
	}

	get hasTranslationError() {
		return this.args.hasTranslationError;
	}

	get canRetry() {
		return this.args.canRetry;
	}

	get metricsPayload() {
		return {
			moduleName: this.args.moduleName,
			moduleId:	this.model.id
		}
	}

	get shouldDisplayTranslationBtn() {
		const hasMinTranslationsElems = this.freddyTranslations.translationEligibleComponents >= MIN_TRANSLATE_ELEMENTS_TO_DISPLAY_BTN;
		return (this.canShowTranlateBtn || hasMinTranslationsElems || this.freddyTranslations.mandateFullPageBadge);
	}

	get hasAgentUpdatedDetectedLanguage() {
		const langChange = this.model.ticketLangChange;
		return isPresent(langChange) && LANGUAGES.some((l) => l.code?.toLowerCase() === langChange.toLowerCase());
	}

	// Agent override from PUT detected-language; otherwise Freddy-detected ticketLang.
	get effectiveFromLanguageCode() {
		return this.hasAgentUpdatedDetectedLanguage
			? this.model.ticketLangChange
			: this.model.detectedLanguage;
	}

	// Show "--" when detection failed, is unsupported, or matches the agent locale — unless the agent picked a language.
	get isLanguageUndetected() {
		if (this.hasAgentUpdatedDetectedLanguage) {
			return false;
		}

		const detectedCode = this.model.detectedLanguage;

		if (!isPresent(detectedCode) || !LANGUAGES.some((l) => l.code?.toLowerCase() === detectedCode.toLowerCase())) {
			return true;
		}

		return !this.freddyTranslations.isNotUserLang(detectedCode);
	}

	get fromLanguageDisplay() {
		if (this.isLanguageUndetected) {
			return '--';
		}

		return getLanguageNameByCode(this.effectiveFromLanguageCode) || this.effectiveFromLanguageCode;
	}

	get toLanguageDisplay() {
		return getLanguageNameByCode(this.currentUser.language) || this.currentUser.language;
	}

	constructor() {
		super(...arguments);

		// TODO: Should add feature check
		this.detectLanguage();

	}

	detectLanguage() {
		if(this.model.detectedLanguage) {
			this.canShowTranlateBtn = this.freddyTranslations.isNotUserLang(this.model.detectedLanguage);
			if(this.canShowTranlateBtn) {
				const payload = this.freddyAddons.getTicketMetricsPayload(this.model.id, 'translator', 'eligible_ticket');
				this.freddyAddons.logMetricsApi.perform({ path: '/translator/click', payload });
			}

			this.enableAutoLiveTranslate();
			return;
		}

		next(() => {
			const modelName = this.model?.constructor?.modelName;
			const detectText = DETECT_CONTENT[modelName].map((key) => this.model[key])?.join(' ').trim().substr(0,MAX_DETECT_TEXT_LENGTH);
			const detectPayload = {
				text: detectText,
				ref: {
					entity: modelName,
					entity_id: this.model.id,
					id: `${modelName}_${this.model.id}`
				}
			}

			// Currently in error scenaio, the user's current language is being set in the component to avoid displaying 'Translate' btn
			this.freddyTranslations.detect(detectPayload, this.onDetect.bind(this));
		})
	}

	sendAutoTranslateMetrics () {
		const payload = this.freddyAddons.getTicketMetricsPayload(this.model.id, 'translator', 'auto_translated');
		this.freddyAddons.logMetricsApi.perform({ path: '/translator/click', payload });
	}

	onDetect(detectedLanguage) {
		this.model.set('detectedLanguage', detectedLanguage);
		this.canShowTranlateBtn = this.freddyTranslations.isNotUserLang(this.model.detectedLanguage);

		this.enableAutoLiveTranslate();
	}

	prepareForTranslation() {
		this.args.clearTranslationCache?.();
		this.args.beginTranslationLoading?.();
	}

	
	@action
	handleTranslationFromQuickAction() {
		// Defer clear + translate — did-update reads the flag in the same computation.
		next(() => {
			if (!this.freddyTranslations.triggerTranslateFromQuickAction) {
				return;
			}

			this.freddyTranslations.clearTriggerTranslateFromQuickAction();

			if (this.liveTranslateOn) {
				this.freddyTranslations.toggleLiveTranslate();
			}

			this.prepareForTranslation();
			this.args.translateEntity?.();
			this.freddyTranslations.toggleLiveTranslate();
		});
	}

	@action
	toggleLiveTranslate() {
		if(this.isTranslationInProgress) {
			this.sendAutoTranslateMetrics();
			return;
		}
		// Resetting livetranslateOn to perform proper full page retry.
		if(this.canRetry){
			this.freddyTranslations.liveTranslateOn = false;
		}
		this.args.translateEntity();
		this.freddyTranslations.toggleLiveTranslate();
	}


	@action
	async onFromLanguageSelect(lang, dropdown) {
		dropdown?.actions?.close();

		const wasLive = this.liveTranslateOn;

		this.prepareForTranslation();

		try {
			await this.model.updateDetectedLanguage({ from_language: lang.code });
			await this.model.reload();

			if (wasLive) {
				// tear down live-translate UI/state before re-translating with the new language
				this.freddyTranslations.toggleLiveTranslate();
			}

			this.args.translateEntity();
			this.freddyTranslations.toggleLiveTranslate();
		} catch {
			if (wasLive !== this.liveTranslateOn) {
				this.freddyTranslations.toggleLiveTranslate();
			}

			this.args.endTranslationLoading?.();
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}


	enableAutoLiveTranslate() {
		next(() => {
			this.isAutoTranslateEnabled() && this.canShowTranlateBtn && this.toggleLiveTranslate();
		})
	}

	isAutoTranslateEnabled() {
		return !this.currentUser.preferences?.auto_translate_disabled;
	}

	/**
	 *
	 * NOTE: Resetting the translation service on destroy instead of route change
	 * as the ticket tab navs also trigger the route change and in turns reverts back the liveTranslate State
	 *
  */
	willDestroy() {
		super.willDestroy(...arguments);
		this.freddyTranslations.reset();
	}

}

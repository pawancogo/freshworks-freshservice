import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import EmberObject from '@ember/object';
import { getOwner } from "@ember/application";
import { run } from '@ember/runloop';
import { singularize } from 'ember-inflector';
import { capitalize } from '@ember/string';
import FreddyTranslationUtil from 'freshservice/Class/freddy/ai-translation/parser-util';
import { uuid } from 'freshservice/helpers/uuid';

export default class FreddyTranslateComponent extends Component {
	@service intl;
	@service store;
	@service inViewport;
	@service router;
	@service('freddy.translations') freddyTranslations;

	@tracked isTranslationAvailable = false;
	@tracked showTranslatedText = false;
	@tracked isTranslationInProgress = false;
	@tracked shouldEnableTranslation = false;
	@tracked hasTranslationError = false;
	@tracked canRetry;
	@tracked translationModel;
	@tracked updatingContentClass = '';

	translatedContent = '';
	el = null;
	uniqueElemId = uuid();
	freddyTranslationUtil = new FreddyTranslationUtil({ isRichText: this.args.isRichText, isRTL: this.freddyTranslations.isRTL });
	toggleFreddyTranslateFn = this.toggleFreddyTranslate.bind(this);
	visibilityTimeout = null;

	get hasTranslationFeature() {
		return this.freddyTranslations.hasFreddyTranslationsEnabled;
	}

	get renderBtnTo() {
		return this.args.renderBtnTo || this.uniqueElemId;
	}

	get enableDetection() {
		return this.args.skipDetection !== true && !this.parentDetectedLanguage;
	}

	get parentDetectedLanguage() {
		return this.hasTranslationFeature && this.args.detectedLanguage;
	}

	get shouldShowTranslateBtn() {
		return !this.args.skipTranlateBtn && this.shouldEnableTranslation;
	}

	get buttonText() {
		let key = 'translate';
		this.isTranslationInProgress && (key = 'translating');
		this.showTranslatedText && (key = 'show_original');
		return this.intl.t(`fs.freddy_translate.${key}`);
	}

	get originalContent() {
		return this.args.model[this.args.attributeName] || this.args.model.get(this.args.attributeName);
	}

	get displayContent() {
		return this.showTranslatedText ? this.translationModel.translatedContent : this.originalContent;
	}

	get buttonClass() {
		const className = 'btn-link freddy-translate-button';
		return className + (this.isTranslationInProgress ? ' in-progress' : '');
	}

	get shouldAllowTranslateApiTrigger() {
		if(!this.shouldEnableTranslation) {
			return false;
		}

		return !this.hasTranslationError || this.canRetry;
	}

	constructor() {
		super(...arguments);

		const modelName = this.args.model?.constructor.modelName;

		// eslint-disable-next-line
		this.translationModel = EmberObject.extend({
			sourceLanguage: this.parentDetectedLanguage,
			modelName: modelName,
			originalContent: this.originalContent,
		}).create(getOwner(this).ownerInjection());

		this.hasTranslationFeature && this.initDetect();
	}

	initDetect() {
		if(this.enableDetection) {
			this.detectLanguage();
		}

		this.onDetectedLangUpdate();
		document.addEventListener('liveTranslate', this.toggleFreddyTranslateFn);
	}

	detectLanguage() {
		// Getting the first 1000 text characters for language detection
		const tempEl = document.createElement('div');
		tempEl.innerHTML = this.translationModel.originalContent;
		const text = tempEl.textContent.trim().substring(0, 1000);

		const content = {
			text,
			ref: {
				entity: this.args.entityName ?? this.translationModel.modelName,
				entity_id: this.args.model?.id,
				id: this.uniqueElemId
			}
		}

		this.freddyTranslations.detect(content, this.onDetect.bind(this));
	}

	// For animating the content transition
	transitionTheNewContent() {
		this.updatingContentClass = 'updating-content';
		run.later(() => {
			this.showTranslatedText = !this.showTranslatedText;
			run.later(() => { this.updatingContentClass = ''; }, 50);
		}, 50);
	}

	updateCanTranslate(canTranslate) {
		this.shouldEnableTranslation = canTranslate;
		if(!this.shouldEnableTranslation) {
			return;
		}
		this.freddyTranslations.updateTranslationEligibleComponents();
		this.freddyTranslations.liveTranslateOn && run.next(this.watchVisibility);
		this.args.mandateFullPageBadge && (this.freddyTranslations.mandateFullPageBadge = true);
	}

	sendMetrics() {

		// In case of test case runs, this will be undefined
		if(!this.router.currentRouteName) {
			return;
		}
		/*  this.router.currentRouteName = 'tickets.show.index'
		*	this.router.currentRouteName.split('.')[0] = 'tickets'
		* 	capitalize(singularize('tickets')) = 'Ticket'
		*/
		const moduleName = capitalize(singularize(this.router.currentRouteName.split('.')[0]));
		const moduleId = this.args.moduleId ?? this.args.model?.id;
		const payload = {
			module_name: moduleName,
			module_id: moduleId,
			event_type: "click",
			feature_name: "translator",
			metric_type: "reply_translated",
		}

		this.freddyTranslations.logMetricsApi.perform({ path: '/translator/click', payload });
	}

	@action
	onDetectedLangUpdate() {
		this.updateCanTranslate(this.freddyTranslations.isNotUserLang(this.parentDetectedLanguage));
	}

	@action
	updateEl() {
		this.el = document.getElementById(`translation-container-${this.uniqueElemId}`);
	}

	@action
	onDetect(detectedLanguage) {
		this.translationModel.set('sourceLanguage', detectedLanguage);
		this.updateCanTranslate(this.freddyTranslations.isNotUserLang(detectedLanguage));
	}

	@action
	watchVisibility() {
		const { onEnter, onExit } = this.inViewport.watchElement(this.el, {
			viewportTolerance: { bottom: 300}
		});

		onEnter(this.translateWhenVisible);
		onExit(this.stopTranslationWhenHidden);
	}

	@action
	stopTranslationWhenHidden() {
		this.visibilityTimeout && run.cancel(this.visibilityTimeout);
	}

	@action
	translateWhenVisible() {
		this.visibilityTimeout = run.later(this.forceTranslate.bind(this), 300);
	}

	@action
	forceTranslate() {
		if(!this.freddyTranslations.liveTranslateOn) {
			return;
		}
		(!this.showTranslatedText) && this.toggleFreddyTranslate();
		this.inViewport.stopWatching(this.el);
	}

	@action
	toggleFreddyTranslate(evt) {
		let isLiveTranslateOnEvent = false;
		if(!this.shouldAllowTranslateApiTrigger) {
			return;
		}

		if(evt?.detail?.liveTranslateOn !== undefined) {
			this.showTranslatedText = !evt.detail.liveTranslateOn;
			isLiveTranslateOnEvent = true;
		}

		if(this.isTranslationAvailable) {
			this.transitionTheNewContent();
			return;
		}
		else if(isLiveTranslateOnEvent) {
			this.watchVisibility();
			return;
		}

		/*Triggering metrics API only when
		* User clicks the module translate button
		* Also it should not be applied on full page translate or retranslate the same module
		*/
		evt && this.sendMetrics();
		this.fetchTranslation();
	}

	@action
	fetchTranslation() {
		if(this.isTranslationInProgress) {
			return;
		}
		this.hasTranslationError = false;
		this.canRetry = false;
		const toTranslate  = this.freddyTranslationUtil.getTranslateArray(this.el);
		this.isTranslationInProgress = true;
		this.freddyTranslations.translate(toTranslate, this.uniqueElemId, this.onTranslationReceived.bind(this));
	}

	@action
	onTranslationReceived(translation, errorCodes) {
		this.isTranslationInProgress = false;

		if(translation.length === 0) {
			this.showTranslatedText = false;
			this.hasTranslationError = true;
			this.canRetry = !errorCodes.includes('VALIDATION_FAILED');
			return;
		}

		this.hasTranslationError = false;
		this.translatedContent = this.freddyTranslationUtil.updatedContent(translation);

		this.translationModel.set('translatedContent', this.translatedContent);
		this.isTranslationAvailable = true;
		this.transitionTheNewContent();
	}

	willDestroy() {
		super.willDestroy(...arguments);
		document.removeEventListener('liveTranslate', this.toggleFreddyTranslateFn);
		this.freddyTranslationUtil.elMapping = null;
		this.freddyTranslationUtil.parsedContent = null;
		this.freddyTranslationUtil = null;
		delete this.el;
	}

}

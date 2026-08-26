import { A } from '@ember/array';
import { action } from '@ember/object';
import Service, { inject as service } from '@ember/service';

import { SURVEY_SERV_MFE_EVENTS } from 'freshservice/constants/survey-serv';

export default class SurveyServService extends Service {
	@service currentUser;
	@service currentAccount;

	surveyServEventHandlerInstance = A([]);
	surveyToken = null;
	surveyServOrgin = this.currentAccount.csatSurvey.iframe_origin;
	addWriteAccessWhileCreating = false;

	get surveyTheme () {
		return this.currentUser.isDarkTheme ? 'dark' : 'light'
	}

	setSurveyToken(token) {
		this.surveyToken = token;
	}

	setupSurveyServIframeEventListeners() {
		window.addEventListener('message', this.onIframeEvent);
		window.addEventListener('fservice:themeUpdated', this.setThemePrefrence);
		this.darkModeMediaQuery = window.matchMedia('(prefers-color-scheme: dark)');
		this.darkModeMediaQuery?.addEventListener('change', this.setThemePrefrence);
	}

	registerEventHandler(handlerInstance) {
		this.surveyServEventHandlerInstance.pushObject?.(handlerInstance);
	}

	unRegisterEventHandler(handlerId) {
		let instance =  this.surveyServEventHandlerInstance.findBy('id', handlerId);
		this.surveyServEventHandlerInstance.removeObject?.(instance);
	}

	@action
	onIframeEvent(event) {
		if (event.origin !== this.surveyServOrgin) { return; }
		const handlerId = event.data?.detail?.query?.type || event.data?.detail?.component;
		let instance =  this.surveyServEventHandlerInstance.findBy('id', handlerId);
		instance?.callback?.(event);
	}

	@action
	setThemePrefrence() {
		const iframeWindow = document.querySelector('#survey-serv-iframe').contentWindow;

		iframeWindow.postMessage( {
			name: SURVEY_SERV_MFE_EVENTS.setData, data: {
				"theme": this.surveyTheme
			}
		}, this.surveyServOrgin);
	}

	@action
	updateSurveyRoleAccess(updatedAccessConfig) {
		const iframeWindow = document.querySelector('#survey-serv-iframe').contentWindow;

		iframeWindow.postMessage( {
			name: SURVEY_SERV_MFE_EVENTS.updateAccessRole, data: {
				role: 'CUSTOM',
				access: updatedAccessConfig
			}
		}, this.surveyServOrgin);
	}

	removeSurveyServIframeEventListeners() {
		window.removeEventListener('message', this.onIframeEvent);
		window.removeEventListener('fservice:themeUpdated', this.setThemePrefrence);
		this.darkModeMediaQuery?.removeEventListener('change', this.setThemePrefrence);
	}

	toggleNewTriggerModalClassName(addClass = true, className) {
		let triggerModal = document.querySelector('.new-survey-trigger-modal');

		if(addClass) {
			triggerModal?.classList?.add?.(className);
		} else {
			triggerModal?.classList?.remove?.(className);
		}
	}

	willDestroy() {
		super.willDestroy(...arguments);

		this.removeSurveyServIframeEventListeners();
	}

}

import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';

import { inject as service } from '@ember/service';
import { getSurveyNavTabs, SURVEY_COUNT_API, SURVEY_MAX_LIMIT_PER_WORKSPACE } from 'freshservice/constants/survey-serv';
import { action } from '@ember/object';
import { hookDynamicBannerBasedCalc	} from 'freshservice/utils/common';
import { SURVEY_TRIGGER_FILTER_TOP_CALC_INFO } from 'freshservice/constants/triggers/form';

export default class ModuleSurveysComponent extends Component {
	@service intl;
	@service store;
	@service fetch;
	@service router;
	@service currentUser;
	@service flashMessages;
	@service currentAccount;

	@tracked canShowReorder = false;
	@tracked surveyStateUpdated = false;
	@tracked surveyLimitPerWorkspace = 0;

	tabs = getSurveyNavTabs(this.currentUser, this.currentAccount.currentWorkspaceId);
	canSurveyCreate = this.currentUser.hasAbility('create_surveys', this.currentAccount.currentWorkspaceId);

	constructor() {
		super(...arguments);

		this.fetchSurveyCount.perform();
	}

	get currentTab() {
		return this.router.currentRoute?.queryParams?.['current_tab'];
	}

	get isSurveyTab() {
		return this.currentTab === 'surveys';
	}

	get showCreateSurveyButton() {
		return this.canSurveyCreate && this.surveyLimitPerWorkspace < SURVEY_MAX_LIMIT_PER_WORKSPACE;
	}

	@(task(function* () {
		try {
			let SURVEY_COUNT_URL = this.intl.formatMessage(SURVEY_COUNT_API, { ws_id: this.currentAccount.currentWorkspaceId });
			let results = yield this.fetch.request(SURVEY_COUNT_URL);
			this.surveyLimitPerWorkspace = results?.count;
		} catch {
			this.flashMessages.clearMessages();
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop()) fetchSurveyCount;

	@action
	onNavBarInsert() {
		const navBarElm = document.querySelector('.multitab-navbar');
		const surveyTriggerBtnElm = document.querySelector('.survey-trigger-btn');
		const surveyTriggerPane = document.querySelector('#panel_triggers');

		hookDynamicBannerBasedCalc([
			{ el: navBarElm },
			{ el: surveyTriggerBtnElm },
			{ el: surveyTriggerPane, setElmCustomProperty: 'height', heightCalcUnit: 'vh', additionalTopSpacing: SURVEY_TRIGGER_FILTER_TOP_CALC_INFO.additionalTopSpacing }
		]);
	}

	@action
	toggleReorderSection(value) {
		this.canShowReorder = value;
	}

	@action
	handleSurveyStateChange() {
		this.surveyStateUpdated = !this.surveyStateUpdated;
	}

	@action
	async handleSurveyDeleteStateChange() {
		this.handleSurveyStateChange();

		await this.fetchSurveyCount.perform();
	}
}

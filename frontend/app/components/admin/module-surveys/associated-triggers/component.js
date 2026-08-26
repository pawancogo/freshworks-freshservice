import Component from '@glimmer/component';

import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { hookDynamicBannerBasedCalc, jsonStringify } from 'freshservice/utils/common';
import { TRIGGERS_PER_SURVEY_LIMIT, SURVEY_TRIGGER_FILTER_TOP_CALC_INFO } from 'freshservice/constants/triggers/form';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

const DEFAULT_FILTER = 'all';
export default class ModuleAssociatedTriggersComponent extends Component {
	@service intl;
	@service store;
	@service flashMessages;
	@service currentAccount;

	@tracked surveyTriggers = [];
	@tracked isInitialDataLoading = true;
	@tracked triggersPerSurveyMaxLimit = 0;

	constructor() {
		super(...arguments);

		this.fetchSurveyTriggersTask.perform(true);
	}

	get surveyId() {
		return this.args.surveyId;
	}

	get disableSurveyLink() {
		return this.surveyTriggers.length >= this.triggersPerSurveyMaxLimit;
	}

	get queryParams() {
		let queryParams = {
			query_hash: jsonStringify([{
				'condition': 'survey_id',
				'operator': 'is_in',
				'value': [this.surveyId]
			}]),
			per_page: TRIGGERS_PER_SURVEY_LIMIT,
			max_trigger_limit: true,
		}

		if (this.currentAccount.currentWorkspaceId === GLOBAL_WORKSPACE_DISPLAY_ID) {
			queryParams['filter'] = DEFAULT_FILTER;
		}

		return queryParams;
	}

	@action
	triggerTabInsert() {
		const triggerTabWrapper = document.querySelector('.associated-trigger-list-container');

		hookDynamicBannerBasedCalc([
			{ el: triggerTabWrapper, setElmCustomProperty: 'height', heightCalcUnit: 'vh', additionalTopSpacing: SURVEY_TRIGGER_FILTER_TOP_CALC_INFO.additionalTopSpacing },
		]);
	}


	@(task(function* (isInit) {
		try {
			yield this.store.query('survey-trigger', {
				...this.queryParams,
			}).then((data) => {
				this.surveyTriggers = data;
				this.triggersPerSurveyMaxLimit = data.meta.max_limit;
			});
		} catch {
			this.flashMessages.clearMessages();
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}

		if (isInit) this.isInitialDataLoading = false;
	}).drop()) fetchSurveyTriggersTask;
}

import Component from '@glimmer/component';

import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { isPresent } from '@ember/utils';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import TimeUtil from 'freshservice/utils/time-util';

import { FETCH_REQ_FEEDBACK_URL, CSAT_RESPOSNE_URL } from 'freshservice/constants/app-components/summary-constants';
export default class AppComponentsTcprCommonSummaryRequesterFeedbackSurveyServModalComponent extends Component {
	@service intl;
	@service fetch;
	@service moment;
	@service flashMessages;
	@service dateTimeFormats;
	@service ('survey-serv') surveyServService;

	@tracked surveyResults = [];
	@tracked selectedSurveyResp = {};
	@tracked surveyResponseData;

	constructor() {
		super(...arguments);
		this.surveyServService.setupSurveyServIframeEventListeners();
		this.fetchSurveyResponseDependencies();
	}

	get showSurveyServResp() {
		return isPresent(this.surveyResponseData?.ss_survey_result);
	}

	async fetchSurveyResponseDependencies() {
		if (this.args.summaryCardMode) {
			await this.fetchAllSurveyResults.perform();
		} else {
			this.selectedSurveyResp = {
				id: this.args.csatRespId
			};
		}
		await this.fetchSelectedSurveyResult.perform();
	}
	
	@(task(function* () {
		const url = this.intl.formatMessage(CSAT_RESPOSNE_URL, { entityId: this.args.entityId });

		let resp = yield this.fetch.request(url).catch(() => {
			let errorMsg = this.intl.t('fs.errors.something_went_wrong');
			this.flashMessages.danger(errorMsg);
		});
		
		this.surveyResults = resp?.survey_results || [];
		this.selectedSurveyResp = this.surveyResults?.[0] || {};
	}).drop()) fetchAllSurveyResults;

	@(task(function* () {
		const url = `${FETCH_REQ_FEEDBACK_URL}/${this.selectedSurveyResp.id}`;
		this.surveyResponseData = null;

		let resp = yield this.fetch.request(url).catch(() => {
			let errorMsg = this.intl.t('fs.errors.something_went_wrong');
			this.flashMessages.danger(errorMsg);
		});
		
		this.surveyResponseData = resp;
	}).drop()) fetchSelectedSurveyResult;

	@action
	async updateSelectedSurveyResp(result, dropdown) {
		dropdown?.actions?.close();
		this.selectedSurveyResp = result;
		await this.fetchSelectedSurveyResult.perform();
	}

	@action
	feedbackRatedDate(createdAt) {
		let format = this.dateTimeFormats.getFormat['dateTimeAtWithoutSecsAt']
		let formattedDate = TimeUtil.formatDate(createdAt, format, this.moment)
		return formattedDate;
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.surveyServService.removeSurveyServIframeEventListeners();
	}
}

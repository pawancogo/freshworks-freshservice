import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';

import { action } from '@ember/object';
import { inject as service } from '@ember/service';

export default class AppComponentsTcprCommonSummaryRequesterFeedbackComponent extends Component {
	@tracked openFeedbackModal = false;
	@service currentAccount;

	hasCsatSurveyServEnabled = this.currentAccount.hasTempFeature('csat_survey_serv');

	get viewFeedbackBtnId() {
		return this.args.convoId || 'summary-feedback'
	}

	get showSurveyServFeedback() {
		return this.hasCsatSurveyServEnabled && (this.surveyServFeedbackCount || this.recentSurvey);
	}

	get recentSurvey() {
		return this.args.surveyResult;
	}

	get surveyServFeedbackCount() {
		return this.args.csatResponseCount;
	}

	get viewResponseText() {
		return this.surveyServFeedbackCount ? 'fs.surveys.view_responses' : 'fs.surveys.view_response';
	}

	get isMigratedSurvey() {
		// Have two cases for old survey where the score data sent from BE can be null or '-'
		const surveyScore = this.recentSurvey.score;
		return (surveyScore && (surveyScore != '-'));
	}

	get getScore() {
		return `${this.recentSurvey.score.acquired_score}/${this.recentSurvey.score.total_score}`
	}

	@action
	toggleFeedbackSummary() {
		this.openFeedbackModal = !this.openFeedbackModal;
	}
}

import Component from '@glimmer/component';

import { A } from '@ember/array';
import { inject as service } from '@ember/service';
import TimeUtil from 'freshservice/utils/time-util';
import { CSAT_RATING_SVG_PATHS, RATING_QUESTION_TYPE_ID, TEXT_QUESTION_TYPE_ID } from 'freshservice/constants/app-components/summary-constants';

export default class AppComponentsTcprCommonSummaryRequesterFeedbackSurveyServOldRespModalComponent extends Component {
	@service intl;
	@service fetch;
	@service moment;
	@service flashMessages;
	@service dateTimeFormats;

	constructor() {
		super(...arguments);
		this.questionnaireResponses = this.processSurveyResult(this.args.feedbackData.survey_result);
	}

	get feedbackData() {
		return this.args.feedbackData;
	}

	get feedbackRatedDate() {
		const format = this.dateTimeFormats.getFormat['dateTimeAtWithoutSecsAt']
		const formattedDate = TimeUtil.formatDate(this.feedbackData?.survey_result?.updated_at, format, this.moment)
		return this.intl.t("fs.tickets.details.requester_feedback.modal.response_time", { date: formattedDate });
	}
	
	get isMigratedSurvey() {
		const surveyScore = this.feedbackData.score;
		return (surveyScore && (surveyScore != '-'));
	}

	get getScore() {
		return this.isMigratedSurvey && 
		`${this.feedbackData?.score?.acquired_score}/${this.feedbackData?.score?.total_score}`
	}
	
	processSurveyResult(feedbackResp) {
		let questionnaireResponses = A([]);
		let surveyQuestionare = A(feedbackResp.survey.survey_questions);
		
		Object.entries(feedbackResp.response_data).forEach(([questionId, answerId]) => {
			let questionnaireHash = {};
			let questionData = surveyQuestionare.findBy('id', parseInt(questionId));
			let answerChoices = A(questionData.survey_question_choices);
			let selectionAnswerHash = null;
			
			questionnaireHash.question = questionData.question;
			questionnaireHash.position = questionData.position;
			
			if(questionData.question_type == RATING_QUESTION_TYPE_ID) {
				questionnaireHash.isStarRating = true;
				questionnaireHash.totalStars = answerChoices.length;
			}

			if(questionData.question_type == TEXT_QUESTION_TYPE_ID) {
				questionnaireHash.isTextQuestion = true;
			}
			
			if(answerChoices.length) {
				selectionAnswerHash = answerChoices.find(choice => choice.id == answerId);
			} else {
				selectionAnswerHash = { option: answerId };
			}

			questionnaireHash.answer = selectionAnswerHash.option;

			if(questionData.emoticon) {
				questionnaireHash.emoticon = this.getEmoticonURLById(selectionAnswerHash.emoticon)
			}

			questionnaireResponses.push(questionnaireHash);
		});

		return questionnaireResponses.sortBy('position');
	}

	getEmoticonURLById(emoticonId) {
		return CSAT_RATING_SVG_PATHS[`csat_${emoticonId}`];
	}
}

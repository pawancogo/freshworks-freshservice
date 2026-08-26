import Controller from '@ember/controller';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';

export default class SurveysEditController extends Controller {
	@tracked nestedBreadCrumbName;
	@tracked triggerTabLoaded = false;
	@tracked triggerTabVisible = false;
	@tracked surveyStateUpdated = false;
	
	get breadcrumbs() {
		return  [
			{
			  title: this.intl.t("fs.surveys.title"),
			  testId: 'survey-index',
			  linkToPjax: {
				transitionTo: {
				  name: "admin.surveys.index",
				},
			  },
			},
			{
				title: this.nestedBreadCrumbName,
				testId: 'survey-edit-title'
			}
		];
	}

	@action
	setBreadCrumbSurveyName(surveyName) {
		this.nestedBreadCrumbName = surveyName;
	}

	@action
	handleTabSwitch(tabVisible, surveyId) {
		this.triggerTabVisible = tabVisible;
		this.triggerTabLoaded = true; // it will loaded the associated trigger component on first tab switch
	}

	@action
	handleSurveyStateChange() {
		this.surveyStateUpdated = !this.surveyStateUpdated;
	}
}

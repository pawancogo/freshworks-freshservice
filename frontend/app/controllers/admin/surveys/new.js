import Controller from '@ember/controller';
import { inject as service } from '@ember/service';

export default class SurveysIndexController extends Controller {
	@service intl;

	get breadcrumbs() {
		return  [
			{
			  title: this.intl.t("fs.surveys.title"),
			  testId: "surveys-title",
			  linkToPjax: {
				transitionTo: {
				  name: "admin.surveys.index",
				},
			  },
			},
			{
				title: this.intl.t("fs.surveys.create_survey"),
				testId: "create-survey-title"
			}
		];
	}
}

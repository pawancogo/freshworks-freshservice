import Controller from '@ember/controller';
import { inject as service } from '@ember/service';

export default class SurveysIndexController extends Controller {
	@service intl;

	queryParams = ['current_tab'];

	get breadcrumbs() {
		return  [
			{
				title: this.intl.t("fs.surveys.title"),
				testId: "surveys-title"
			}
		];
	}
}

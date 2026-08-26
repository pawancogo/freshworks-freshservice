import Controller from '@ember/controller';
import { inject as service } from '@ember/service';
import { ADMIN_ROUTE } from 'freshservice/constants/rails-route';

export default class RecommendedFeaturesController extends Controller {
	@service intl;

	adminURL = ADMIN_ROUTE;

	queryParams = ['goal', 'feature'];
	goal = null;
	feature = null;

	get breadcrumbs() {
		return  [
			{
				title: this.intl.t("fs.recommended_features.name"),
				testId: "recommended-features-title"
			}
		];
	}
}
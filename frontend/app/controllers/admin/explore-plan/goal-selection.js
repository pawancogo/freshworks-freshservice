import Controller from '@ember/controller';
import { ADMIN_ROUTE } from 'freshservice/constants/rails-route';

export default class AdminExplorePlanGoalSelectionController extends Controller {
	adminURL = ADMIN_ROUTE;

	get breadcrumbs() {
		return  [
			{
				title: this.intl.t("fs.admin"),
				testId: 'admin',
				href: this.adminURL
			},
			{
				title: this.intl.t("thp_plan.explore_plan"),
				testId: 'explore-plan'
			}
		];
	}
}

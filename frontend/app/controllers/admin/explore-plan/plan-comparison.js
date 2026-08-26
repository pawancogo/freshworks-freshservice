import Controller from '@ember/controller';
import { MODULE_URLS } from 'freshservice/utils/common';

export default class AdminExplorePlanPlanComparisonController extends Controller {
	adminHomeUrl = MODULE_URLS.admin_home;

	get breadcrumbs() {
		return  [
			{
				title: this.intl.t("fs.admin"),
				testId: "admin",
				href: "/" + this.adminHomeUrl
			},
			{
				title: this.intl.t("thp_plan.explore_plan"),
				testId: "explore_plan",
				linkToPjax: {
					transitionTo: {
						name: "admin.explore-plan.goal-selection",
					},
				}
			},
			{
				title: this.intl.t("thp_plan.compare_plans.page_title"),
				testId: "compare-plans-page-title"
			}
		];
	}
}

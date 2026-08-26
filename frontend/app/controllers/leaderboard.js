import Controller from '@ember/controller';
import { action } from '@ember/object';
import { MODULE_URLS } from 'freshservice/utils/common';

export default class LeaderboardController extends Controller {
	queryParams = [ 'date_range' ];

	date_range = null;
	dashboardHomeUrl  = `/${MODULE_URLS.dashboard}`;

	get breadcrumbs() {
		return  [
			{
				title: this.intl.t("fs.dashboard.title"),
				testId: "dashboard-title",
				linkToPjax: {
					transitionTo: {
						name: "dashboard.index",
					},
				}
			},
			{
				title: this.intl.t("fs.leaderboard.title"),
				testId: "leaderboard-title"
			}
		];
	}

	@action
	routeToSelfWithParams(params) {
		this.send('updateParams', params);
	}
}

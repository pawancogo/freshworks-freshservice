import { tracked } from "@glimmer/tracking";

import Controller from "@ember/controller";
import { action } from "@ember/object";

import MODULE_CONFIG from 'freshservice/constants/tasks/module-config';

export default class TasksViewShowController extends Controller {
	@tracked page = 1;
	@tracked per_page = 30;
	@tracked query_hash = undefined;
	@tracked order_by = undefined;
	@tracked order_type = undefined;
	@tracked default_query = undefined;

	queryParams = MODULE_CONFIG.queryParams;
	/**
	 * Function: resetViewQueryParams
	 *
	 * When a view is created, it is transitioned to new route, thus old view queryHash if applied is
	 * persisted in link href. So the queryHash is reset to empty string before transitioning to new route.
	 *
	 */
	@action
	resetViewQueryParams() {
		this.page = 1;
		this.order_by = undefined;
		this.order_type = undefined;
		this.query_hash = undefined;
		this.default_query = undefined;
	}

	/**
	 * Function: updateIndexPage
	 *
	 * updateIndexPage is trigged when queryParams are changed from UI, this will directly hit the show route
	 * and not the index route
	 */
	@action
	updateIndexPage(queryParams, model) {
		/*
		* Handled for dashboard redirection - default_query should be undefined
		* when queryparams is applied in list page
		*/
		queryParams['default_query'] = undefined;
		this.transitionToRoute(MODULE_CONFIG.viewRoute, model.id, { queryParams: queryParams });
	}
}

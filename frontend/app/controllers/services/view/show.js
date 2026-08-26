import Controller from '@ember/controller';

import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

import { TABLE_CONFIG } from 'freshservice/constants/services/table-config';
import { MODULE_CONFIG } from 'freshservice/constants/services/module-config';

export default class ServiceViewShowController extends Controller {

	/**
	 * Supported query params
	 *
	 * 'order_by' : Sorting attribute
	 * 'order_type'     : Sort direction ('asc' | 'desc')
	 * 'per_page'  : No. of records per page
	 * 'page'    : Current page number
	 */
	queryParams = MODULE_CONFIG.queryParams;

	@service('services') servicesService;
	@service currentAccount;
	@service router;

	/**
	 * Defaults
	 */
	@tracked page = TABLE_CONFIG.DEFAULT_QUERY_PARAM_VALUES.page;
	//@tracked per_page = TABLE_CONFIG.DEFAULT_QUERY_PARAM_VALUES.per_page;
	@tracked order_by = TABLE_CONFIG.DEFAULT_QUERY_PARAM_VALUES.order_by;
	@tracked order_type = TABLE_CONFIG.DEFAULT_QUERY_PARAM_VALUES.order_type;

	/**
	 * Function: resetViewQueryParams
	 *
	 * When a view is created, it is transitioned to new route, thus old view queryHash if applied is
	 *	persisted in link href. So the queryHash is reset to empty string before transitioning to new route.
	 *
	 */
	@action
	resetViewQueryParams() {
		this.page = TABLE_CONFIG.DEFAULT_QUERY_PARAM_VALUES.page;
		//this.per_page = TABLE_CONFIG.DEFAULT_QUERY_PARAM_VALUES.per_page;
		this.order_by = TABLE_CONFIG.DEFAULT_QUERY_PARAM_VALUES.order_by;
		this.order_type = TABLE_CONFIG.DEFAULT_QUERY_PARAM_VALUES.order_type;
		// delete pageParams in localStorage whem view is created/deleted/updated/changed/cancelled
		this.servicesService.pageParamsPref = {};
	}

	/**
	 * Function: updateIndexPage
	 *
	 * updateIndexPage is trigged when queryParams are changed from UI, this will directly hit index route
	 *
	 */
	@action
	updateIndexPage(queryParams, view) {
		this.servicesService.viewQueryHash = queryParams.query_hash;
		queryParams.query_hash = queryParams.query_hash || undefined ;
		this.router.transitionTo(MODULE_CONFIG.viewRoute, view.id, { queryParams });
	}
}

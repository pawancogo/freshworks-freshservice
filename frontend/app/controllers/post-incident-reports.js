import Controller from '@ember/controller';

import { action } from '@ember/object';
import { inject as service } from '@ember/service';

import {
	MODULE_CONFIG,
} from 'freshservice/constants/post-incident-reports/list';
export default class PostIncidentReportsController extends Controller {
	/**
	 * Supported query params
	 *
	 * 'order_by' : Sorting attribute
	 * 'order_type'     : Sort direction ('asc' | 'desc')
	 * 'per_page'  : No. of records per page
	 * 'page'    : Current page number
	 */
	queryParams = [...MODULE_CONFIG.queryParams];

	@service router;
	@service('post-incident-reports') postIncidentReportsService;

	/**
	 * Function: updateIndexPage
	 *
	 * updateIndexPage is trigged when queryParams are changed from UI, this will directly hit index route
	 *
	 */
	@action
	updateIndexPage(queryParams) {
		this.postIncidentReportsService.pageParamsPref = {
			...(this.postIncidentReportsService?.pageParamsPref || {}),
			...queryParams,
		};
		let params = this.postIncidentReportsService.pageParamsPref;
		this.router.transitionTo({ queryParams: params });
	}
}

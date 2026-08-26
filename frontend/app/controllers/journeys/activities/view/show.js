import { tracked } from '@glimmer/tracking';
import ModuleViewShowController from 'freshservice/Class/controllers/module-view-show';
import { MODULE_CONFIG } from 'freshservice/constants/journeys/activities/module-config';
import { action } from '@ember/object';
export default class JourneysActivitiesViewShowController extends ModuleViewShowController {
	@tracked per_page = undefined;

	constructor() {
		const options = {
			moduleConfig: MODULE_CONFIG
		};
		super(options, ...arguments);
	}

	@action
	resetViewQueryParams() {
		this.page = 1;
		this.per_page = undefined;
		this.order_by = undefined;
		this.order_type = undefined;
		this.query_hash = undefined;
		this.advanced_query_hash = undefined;
	}
}

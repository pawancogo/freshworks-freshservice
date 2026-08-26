import ModuleViewIndexRoute from 'freshservice/Class/routes/module-view-index';
import { MODULE_CONFIG } from 'freshservice/constants/alerts/module-config';
import { inject as service } from '@ember/service';

/**
 * @public
 * @class AlertsViewIndexRoute
 * @extends ModuleViewIndexRoute
 * @description
 *  - Extends the multiple query-param based conditional redirection logics from the parent
 */
export default class AlertsViewIndexRoute extends ModuleViewIndexRoute {

	@service store;

	constructor() {
		const options = {
			module: 'alert',
			moduleConfig: MODULE_CONFIG
		};
		super(options, ...arguments);
	}
}

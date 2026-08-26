import ModuleViewShowController from 'freshservice/Class/controllers/module-view-show';
import { MODULE_CONFIG } from 'freshservice/constants/alerts/module-config';

/**
 * @public
 * @class AlertsViewShowController
 * @extends ModuleViewShowController
 * @description
 *  - Extends the controller logic from the parent
 */
export default class AlertsViewShowController extends ModuleViewShowController {
	constructor() {
		const options = {
			moduleConfig: MODULE_CONFIG
		};
		super(options, ...arguments);
	}
}

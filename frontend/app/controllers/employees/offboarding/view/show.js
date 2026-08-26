import ModuleViewShowController from 'freshservice/Class/controllers/module-view-show';
import { MODULE_CONFIG } from 'freshservice/constants/employees/offboarding/module-config';

/**
 * @public
 * @class OffboardingRequestsViewShowController
 * @extends ModuleViewShowController
 * @description
 *  - Extends the controller logic from the parent
 */
export default class OffboardingRequestsViewShowController extends ModuleViewShowController {
	constructor() {
		const options = {
			moduleConfig: MODULE_CONFIG
		};
		super(options, ...arguments);
	}
}

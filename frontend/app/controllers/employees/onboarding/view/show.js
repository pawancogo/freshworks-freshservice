import ModuleViewShowController from 'freshservice/Class/controllers/module-view-show';
import { MODULE_CONFIG } from 'freshservice/constants/employees/onboarding/module-config';

/**
 * @public
 * @class OnboardingRequestsViewShowController
 * @extends ModuleViewShowController
 * @description
 *  - Extends the controller logic from the parent
 */
export default class OnboardingRequestsViewShowController extends ModuleViewShowController {
	constructor() {
		const options = {
			moduleConfig: MODULE_CONFIG
		};
		super(options, ...arguments);
	}
}

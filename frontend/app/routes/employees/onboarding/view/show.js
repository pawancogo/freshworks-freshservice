import ModuleViewShowRoute from 'freshservice/Class/routes/module-view-show';
import { MODULE_CONFIG } from 'freshservice/constants/employees/onboarding/module-config';

/**
 * @public
 * @class OnboardingViewShowRoute
 * @extends ModuleViewShowRoute
 * @description
 *  - Extends the query param handling & dept search flag handling from the parent
 */
export default class OnboardingViewShowRoute extends ModuleViewShowRoute {
  
	constructor() {
		const options = {
			module: MODULE_CONFIG.module,
			moduleConfig: MODULE_CONFIG
		};
		super(options, ...arguments);
	}
}

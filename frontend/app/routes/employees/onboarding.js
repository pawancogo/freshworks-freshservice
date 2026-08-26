import ModuleIndexRoute from 'freshservice/Class/routes/module-index';
import { MODULE_CONFIG } from 'freshservice/constants/employees/onboarding/module-config';

export default class ModuleOnboardingIndexRoute extends ModuleIndexRoute {
	constructor() {
		const options = {
			module: MODULE_CONFIG.module,
			moduleConfig: MODULE_CONFIG,
			abilities: {
				view: 'view_all_onboarding_requests'
			},
			features: {
				moduleFeature: 'employee_onboarding'
			}
		};
		super(options, ...arguments);
	}
}

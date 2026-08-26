import ModuleIndexRoute from 'freshservice/Class/routes/module-index';
import { MODULE_CONFIG } from 'freshservice/constants/employees/offboarding/module-config';

export default class ModuleOffboardingIndexRoute extends ModuleIndexRoute {
	constructor() {
		const options = {
			module: MODULE_CONFIG.module,
			moduleConfig: MODULE_CONFIG,
			abilities: {
				view: 'view_all_offboarding_requests'
			},
			features: {
				moduleFeature: 'offboarding'
			}
		};
		super(options, ...arguments);
	}
}

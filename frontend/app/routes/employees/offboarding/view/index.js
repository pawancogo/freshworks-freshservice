import ModuleViewIndexRoute from 'freshservice/Class/routes/module-view-index';

import { MODULE_CONFIG } from 'freshservice/constants/employees/offboarding/module-config';

/**
 * @public
 * @class OffboardingViewIndexRoute
 * @extends ModuleViewIndexRoute
 * @description
 *  - Extends the multiple query-param based conditional redirection logics from the parent
 */
export default class OffboardingViewIndexRoute extends ModuleViewIndexRoute {

	constructor() {
		const options = {
			module: MODULE_CONFIG.module,
			moduleConfig: MODULE_CONFIG
		};
		super(options, ...arguments);
	}
}

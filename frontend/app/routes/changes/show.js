import ModuleShowRoute from 'freshservice/Class/routes/module-show';

import { inject as service } from '@ember/service';
import { MODULE_CONFIG } from 'freshservice/constants/changes/module-config';

/**
 * @public
 * @class ChangesShowRoute
 * @extends ModuleShowRoute
 * @description
 *  - Extends the feature/privilege based redirection logics and get model data, from the parent
 */
export default class ChangesShowRoute extends ModuleShowRoute {
	@service currentUser;

	constructor() {
		const options = {
			module: 'change',
			moduleConfig: MODULE_CONFIG,
			abilities: {
				view: 'view_changes'
			},
		};
		super(options, ...arguments);
	}

	beforeModel() {
		super.beforeModel(...arguments);

		// Only valid ember route landing reaches here
		this.moduleService.resetStates();
		this.moduleService.dynamicNFSFields.resetDynamicNFSFields();
	}
}

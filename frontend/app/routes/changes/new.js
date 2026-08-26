import ModuleNewRoute from 'freshservice/Class/routes/module-new';
import { inject as service } from '@ember/service';

/**
 * @public
 * @class ChangesNewRoute
 * @extends ModuleNewRoute
 * @description
 *  - Extends the feature/privilege based redirection logics from the parent
 */
export default class ChangesNewRoute extends ModuleNewRoute {
	@service currentUser;

	constructor() {
		const options = {
			module: 'change',
			abilities: {
				create: 'create_changes'
			}
		};
		super(options, ...arguments);
	}

	beforeModel(transition) {
		super.beforeModel(...arguments);

		// Only valid ember route landing reaches here

		// Skip resetting states if the next transition is to the same current route,
		// (Ex: Clicking `New Change` link from top nav, while already in the new change page)
		/* istanbul ignore next */
		if (transition.from && transition.from.name === transition.to.name) { return; }

		// Reset states during direct url landing & from other routes
		this.moduleService.resetStates();
		this.moduleService.dynamicNFSFields.resetDynamicNFSFields();
	}
}

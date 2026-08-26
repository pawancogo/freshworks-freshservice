import ModuleShowRoute from 'freshservice/Class/routes/module-show';
import { MODULE_CONFIG } from 'freshservice/constants/releases/module-config';

/**
 * @public
 * @class ProblemsShowRoute
 * @extends ModuleShowRoute
 * @description
 *  - Extends the feature/privilege based redirection logics and get model data, from the parent
 */
export default class ReleasesShowRoute extends ModuleShowRoute {
	constructor() {
		const options = {
			module: 'release',
			moduleConfig: MODULE_CONFIG,
			abilities: {
				view: 'view_releases'
			},
		};
		super(options, ...arguments);
	}

	resetController(controller, isExiting) {
		if (isExiting) {
			// as queryParams is sticky in ember, on leave route resetting queryParams
			controller.set('current_tab', null);
			controller.set('source_page', null);
		}
	}
}

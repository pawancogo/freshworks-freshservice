import ModuleViewShowRoute from 'freshservice/Class/routes/module-view-show';
import { MODULE_CONFIG } from 'freshservice/constants/problems/module-config';

/**
 * @public
 * @class ProblemsViewShowRoute
 * @extends ModuleViewShowRoute
 * @description
 *  - Extends the query param handling & dept search flag handling from the parent
 */
export default class ProblemsViewShowRoute extends ModuleViewShowRoute {
	constructor() {
		const options = {
			module: 'problem',
			moduleConfig: MODULE_CONFIG
		};
		super(options, ...arguments);
	}
}

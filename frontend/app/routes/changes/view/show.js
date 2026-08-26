
import ModuleViewShowRoute from 'freshservice/Class/routes/module-view-show';
import { MODULE_CONFIG } from 'freshservice/constants/changes/module-config';

/**
 * @public
 * @class ChangesViewShowRoute
 * @extends ModuleViewShowRoute
 * @description
 *  - Extends the query param handling & dept search flag handling from the parent
 */
export default class ChangesViewShowRoute extends ModuleViewShowRoute {
	constructor() {
		const options = {
			module: 'change',
			moduleConfig: MODULE_CONFIG
		};
		super(options, ...arguments);
	}
}

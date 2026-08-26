
import ModuleViewShowRoute from 'freshservice/Class/routes/module-view-show';
import { MODULE_CONFIG } from 'freshservice/constants/releases/module-config';

/**
 * @public
 * @class ReleasesViewShowRoute
 * @extends ModuleViewShowRoute
 * @description
 *  - Extends the query param handling & dept search flag handling from the parent
 */
export default class ReleasesViewShowRoute extends ModuleViewShowRoute {
	constructor() {
		const options = {
			module: 'release',
			moduleConfig: MODULE_CONFIG
		};
		super(options, ...arguments);
	}
}

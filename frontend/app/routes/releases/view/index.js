import ModuleViewIndexRoute from 'freshservice/Class/routes/module-view-index';
import { MODULE_CONFIG } from 'freshservice/constants/releases/module-config';

/**
 * @public
 * @class ReleasesViewIndexRoute
 * @extends ModuleViewIndexRoute
 * @description
 *  - Extends the multiple query-param based conditional redirection logics from the parent
 */
export default class ReleasesViewIndexRoute extends ModuleViewIndexRoute {
	constructor() {
		const options = {
			module: 'release',
			moduleConfig: MODULE_CONFIG
		};
		super(options, ...arguments);
	}
}

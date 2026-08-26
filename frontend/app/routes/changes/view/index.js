import ModuleViewIndexRoute from 'freshservice/Class/routes/module-view-index';
import { MODULE_CONFIG } from 'freshservice/constants/changes/module-config';

/**
 * @public
 * @class ChangesViewIndexRoute
 * @extends ModuleViewIndexRoute
 * @description
 *  - Extends the multiple query-param based conditional redirection logics from the parent
 */
export default class ChangesViewIndexRoute extends ModuleViewIndexRoute {
	constructor() {
		const options = {
			module: 'change',
			moduleConfig: MODULE_CONFIG
		};
		super(options, ...arguments);
	}
}

import ModuleViewIndexRoute from 'freshservice/Class/routes/module-view-index';
import { MODULE_CONFIG } from 'freshservice/constants/problems/module-config';

/**
 * @public
 * @class ProblemsViewIndexRoute
 * @extends ModuleViewIndexRoute
 * @description
 *  - Extends the multiple query-param based conditional redirection logics from the parent
 */
export default class ProblemsViewIndexRoute extends ModuleViewIndexRoute {
	constructor() {
		const options = {
			module: 'problem',
			moduleConfig: MODULE_CONFIG
		};
		super(options, ...arguments);
	}
}

import ModuleViewIndexRoute from 'freshservice/Class/routes/module-view-index';

import { MODULE_CONFIG } from 'freshservice/constants/journeys/activities/module-config';

/**
 * @public
 * @class JourneysActivitiesViewIndexRoute
 * @extends ModuleViewIndexRoute
 * @description
 *  - Extends the multiple query-param based conditional redirection logics from the parent
 */
export default class JourneysActivitiesViewIndexRoute extends ModuleViewIndexRoute {

	constructor() {
		const options = {
			module: MODULE_CONFIG.module,
			moduleConfig: MODULE_CONFIG
		};
		super(options, ...arguments);
	}
}

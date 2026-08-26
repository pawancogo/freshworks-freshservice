import ModuleNewRoute from 'freshservice/Class/routes/module-new';

/**
 * @public
 * @class ReleasesNewRoute
 * @extends ModuleNewRoute
 * @description
 *  - Extends the feature/privilege based redirection logics from the parent
 */
export default class ReleasesNewRoute extends ModuleNewRoute {	
	constructor() {
		const options = {
			module: 'release',
			abilities: {
				create: 'create_releases'
			}
		};
		super(options, ...arguments);
	}
}

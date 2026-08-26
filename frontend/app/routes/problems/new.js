import ModuleNewRoute from 'freshservice/Class/routes/module-new';

/**
 * @public
 * @class ProblemsNewRoute
 * @extends ModuleNewRoute
 * @description
 *  - Extends the feature/privilege based redirection logics from the parent
 */
export default class ProblemsNewRoute extends ModuleNewRoute {	
	constructor() {
		const options = {
			module: 'problem',
			abilities: {
				create: 'create_problems'
			}
		};
		super(options, ...arguments);
	}
}

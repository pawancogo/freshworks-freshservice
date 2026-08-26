import ModuleIndexRoute from 'freshservice/Class/routes/module-index';
import { MODULE_CONFIG } from 'freshservice/constants/problems/module-config';

export default class ProblemsIndexRoute extends ModuleIndexRoute {
	constructor() {
		const options = {
			module: 'problem',
			moduleConfig: MODULE_CONFIG,
			abilities: {
				view: 'view_problems'
			},
			features: {
				moduleFeature: 'itil_modules'
			}
		};
		super(options, ...arguments);
	}
}

import ModuleIndexRoute from 'freshservice/Class/routes/module-index';
import { MODULE_CONFIG } from 'freshservice/constants/changes/module-config';

export default class ChangesIndexRoute extends ModuleIndexRoute {
	constructor() {
		const options = {
			module: 'change',
			moduleConfig: MODULE_CONFIG,
			abilities: {
				view: 'view_changes'
			},
			features: {
				moduleFeature: 'itil_modules'
			}
		};
		super(options, ...arguments);
	}
}

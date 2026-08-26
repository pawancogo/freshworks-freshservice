import ModuleIndexRoute from 'freshservice/Class/routes/module-index';
import { MODULE_CONFIG } from 'freshservice/constants/releases/module-config';

export default class ReleasesIndexRoute extends ModuleIndexRoute {
	constructor() {
		const options = {
			module: 'release',
			moduleConfig: MODULE_CONFIG,
			abilities: {
				view: 'view_releases'
			},
			features: {
				moduleFeature: 'itil_modules'
			}
		};
		super(options, ...arguments);
	}
}

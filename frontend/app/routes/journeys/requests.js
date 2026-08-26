import ModuleIndexRoute from 'freshservice/Class/routes/module-index';
import { MODULE_CONFIG } from 'freshservice/constants/journeys/requests/module-config';

export default class JourneyRequestsIndexRoute extends ModuleIndexRoute {
	constructor() {
		// Todo: check for journeys feature
		const options = {
			module: MODULE_CONFIG.module,
			moduleConfig: MODULE_CONFIG,
			abilities: {
				view: 'view_journey_requests'
			},
			//To view journey modules, journeys features should be enabled
			features: {
				moduleFeature: 'journeys'
			}
		};
		super(options, ...arguments);
	}
}

import ModuleIndexRoute from 'freshservice/Class/routes/module-index';
import { MODULE_CONFIG } from 'freshservice/constants/journeys/activities/module-config';

export default class JourneyActivitiesIndexRoute extends ModuleIndexRoute {
	constructor() {
		const options = {
			module: MODULE_CONFIG.module,
			moduleConfig: MODULE_CONFIG,
			abilities: {
				view: 'view_journey_requests'
			},
			features: {
				moduleFeature: 'journeys',
				moduleTempFeature: 'esm_jnys_activity_list'
			}
		};
		super(options, ...arguments);
	}
}

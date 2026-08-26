import ModuleViewShowController from 'freshservice/Class/controllers/module-view-show';
import { MODULE_CONFIG } from 'freshservice/constants/journeys/requests/module-config';

/**
 * @public
 * @class JourneyRequestsViewShowController
 * @extends ModuleViewShowController
 * @description
 *  - Extends the controller logic from the parent
 */
export default class JourneyRequestsViewShowController extends ModuleViewShowController {
	constructor() {
		const options = {
			moduleConfig: MODULE_CONFIG
		};
		super(options, ...arguments);
	}
}

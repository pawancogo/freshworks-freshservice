import ModuleShowController from 'freshservice/Class/controllers/module-show';
import { MODULE_CONFIG } from 'freshservice/constants/changes/module-config';

/**
 * @public
 * @class ChangesShowController
 * @extends ModuleShowController
 * @description
 *  - Extends the controller logic from the parent
 */
export default class ChangesShowController extends ModuleShowController {
	constructor() {
		const options = {
			moduleConfig: MODULE_CONFIG
		};
		super(options, ...arguments);
	}
}

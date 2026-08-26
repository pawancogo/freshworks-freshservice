import ModuleShowController from 'freshservice/Class/controllers/module-show';
import { MODULE_CONFIG } from 'freshservice/constants/problems/module-config';

/**
 * @public
 * @class ProblemsShowController
 * @extends ModuleShowController
 * @description
 *  - Extends the controller logic from the parent
 */
export default class ProblemsShowController extends ModuleShowController {
	constructor() {
		const options = {
			moduleConfig: MODULE_CONFIG
		};
		super(options, ...arguments);
	}
}

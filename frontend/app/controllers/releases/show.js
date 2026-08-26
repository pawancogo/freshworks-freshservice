import ModuleShowController from 'freshservice/Class/controllers/module-show';
import { MODULE_CONFIG } from 'freshservice/constants/releases/module-config';

export default class ReleasesShowController extends ModuleShowController {
	constructor() {
		const options = {
			moduleConfig: MODULE_CONFIG
		};
		super(options, ...arguments);
	}
}
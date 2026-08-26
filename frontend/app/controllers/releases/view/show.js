import ModuleViewShowController from 'freshservice/Class/controllers/module-view-show';
import { MODULE_CONFIG, EMPTY_STATE_CONFIG } from 'freshservice/constants/releases/module-config';
import { inject as service } from '@ember/service';

/**
 * @public
 * @class ReleasesViewShowController
 * @extends ModuleViewShowController
 * @description
 *  - Extends the controller logic from the parent
 */
export default class ReleasesViewShowController extends ModuleViewShowController {
	@service intl;

	get breadcrumbs() {
		return [
			{
				title: this.intl.t("fs.modules.Releases"),
				testId: 'releases-title'
			}
		];
	} 

	constructor() {
		const options = {
			moduleConfig: MODULE_CONFIG,
			emptyStateConfig: EMPTY_STATE_CONFIG
		};
		super(options, ...arguments);
	}
}

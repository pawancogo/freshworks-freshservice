import ModuleViewShowController from 'freshservice/Class/controllers/module-view-show';
import { MODULE_CONFIG, EMPTY_STATE_CONFIG } from 'freshservice/constants/problems/module-config';
import { inject as service } from '@ember/service';

/**
 * @public
 * @class ProblemsViewShowController
 * @extends ModuleViewShowController
 * @description
 *  - Extends the controller logic from the parent
 */
export default class ProblemsViewShowController extends ModuleViewShowController {
	@service intl;

	constructor() {
		const options = {
			moduleConfig: MODULE_CONFIG,
			emptyStateConfig: EMPTY_STATE_CONFIG
		};
		super(options, ...arguments);
	}

	get breadcrumbs() {
		return [
			{
				title: this.intl.t("fs.modules.Problems"),
				testId: 'problems-title'
			}
		];
	}
}

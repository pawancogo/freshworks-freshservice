import ModuleViewShowController from 'freshservice/Class/controllers/module-view-show';
import { MODULE_CONFIG, EMPTY_STATE_CONFIG } from 'freshservice/constants/changes/module-config';

/**
 * @public
 * @class ChangesViewShowController
 * @extends ModuleViewShowController
 * @description
 *  - Extends the controller logic from the parent
 */
export default class ChangesViewShowController extends ModuleViewShowController {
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
                title: this.intl.t("fs.modules.Changes"),
                testId: 'changes-title'
            }
        ];
    }
}

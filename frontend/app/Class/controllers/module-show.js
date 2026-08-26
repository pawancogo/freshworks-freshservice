import Controller from '@ember/controller';
import { assert } from '@ember/debug';
import { isPresent } from '@ember/utils';

/**
 * @public
 * @class ModuleShowController
 * @extends {Controller}
 * @description - Base class for all the module show controllers
 */
export default class ModuleShowController extends Controller {
    queryParams = {};

    constructor(options, ...args) {
		// Assert mandatory params
		assert(
			'moduleConfig data is required to load module show controller',
			isPresent(options.moduleConfig)
		);

		super(...args);

		const { moduleConfig } = options;
		this.queryParams = moduleConfig.detailsQueryParams;
	}

	resetController(controller, isExiting) {
		if (isExiting) {
			controller.set('current_tab', null);
			controller.set('editor', null);
			controller.set('meeting_id', null);
		}
	}
}

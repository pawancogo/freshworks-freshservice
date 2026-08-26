import { inject as service } from '@ember/service';
import ModuleViewShowRoute from 'freshservice/Class/routes/module-view-show';
import { MODULE_CONFIG } from 'freshservice/constants/alerts/module-config';

/**
 * @public
 * @class AlertsViewShowRoute
 * @extends ModuleViewShowRoute
 * @description
 *  - Extends the query param handling & dept search flag handling from the parent
 */
export default class AlertsViewShowRoute extends ModuleViewShowRoute {

	@service agentsGroups;

	constructor() {
		const options = {
			module: 'alert',
			moduleConfig: MODULE_CONFIG
		};
		super(options, ...arguments);
	}

	async _loadView(viewId, handleFailure) {
		await this.agentsGroups.taskInstance;
		const view = await this.store
									.findRecord(this.moduleConfig.moduleViewModel, viewId, { reload: true })
									.catch(handleFailure.bind(this));
		!view && handleFailure.call(this);
		return view;
	}

}

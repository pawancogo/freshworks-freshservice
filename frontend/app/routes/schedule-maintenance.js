import Route from '@ember/routing/route';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { PRIMARY_WORKSPACE_ID } from 'freshservice/constants/workspace/migrate';
export default class ScheduleMaintenance extends Route {
  @service store;
	@service currentAccount;
	@service agentsGroups;

	queryParams = {
		maintenanceWindowId: { refreshModel: true }
	};


	model(params) {
		if(params.maintenanceWindowId) {
			return this.store.findRecord('maintenance-window', params.maintenanceWindowId);
		}
		return this.store.createRecord('maintenance-window'); // To create SM without maintenance window
	}

	async afterModel(model){
		const workspaceId = model.workspaceId || PRIMARY_WORKSPACE_ID;
		if(this.currentAccount.hasFeature('status_page')) {
			const statusPageRecord = await this.store.findAll('status-page',{ adapterOptions : { workspaceId } });
			if(statusPageRecord?.firstObject?.id) {
				this.statusPage = statusPageRecord.firstObject;
			}
		}
		await this.agentsGroups.taskInstance;
	}

	setupController(controller) {
		super.setupController(...arguments);
		controller.set('statusPage', this.statusPage);
	}

	@action
	refreshRoute() {
		this.refresh();
	}

	//TODO: When Ember ng-progress is implemented without jQuery, the below code can be removed.
	@action
	willTransition() {
		return false;
	}

	@action
	didTransition() {
		return false;
	}

	@action
	error() {
		return false;
	}

}

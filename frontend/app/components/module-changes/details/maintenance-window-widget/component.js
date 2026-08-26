import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';

import { inject as service } from '@ember/service';
import { action } from '@ember/object';

import { task } from 'ember-concurrency';

import { WIDGET_ID_BY_NAME, MAINTENANCE_WINDOW } from 'freshservice/constants/widgets-sidebar/changes/details';
import { PRIMARY_WORKSPACE_ID } from 'freshservice/constants/workspace/migrate';


export default class ModuleChangesDetailsMaintenanceWindowWidgetComponent extends Component {

	@service intl;
	@service store;
	@service moduleFields;
	@service currentAccount;

	@tracked statusPage;
	@tracked statusPages;
	@tracked statusMaintenance;
	@tracked statusMaintenances;
	@tracked isPostUpsertRefresh = false;

	constructor() {
		super(...arguments);
		this.fetchStatusPageAndDependencies.perform();
	}

	get workspaceId() {
		return this.args.model.workspaceId || PRIMARY_WORKSPACE_ID;
	}

	get widgetId() {
		return WIDGET_ID_BY_NAME[MAINTENANCE_WINDOW];
	}

	get maintenanceWindow() {
		return this.args.model.maintenanceWindow;
	}

	get maintenanceWindowLabel() {
		return this.args.defaultFieldsWithCustomLabel?.change_window;
	}

	get statusPageLoading() {
		return this.fetchStatusPageAndDependencies.isRunning;
	}

	get statusMaintenanceLoading() {
		if (this.isPostUpsertRefresh && this.fetchStatusMaintenanceDetails.isRunning) {
			return false;
		}
		return this.fetchStatusPageAndDependencies.isRunning || this.fetchStatusMaintenanceDetails.isRunning;
	}

	@(task(function* () {
		// Not using `findAll` here as it will return the fetched data as well as ember store data which will go wrong in our usecase as we are doing `?.firstObject`.
		const allStatusPages = yield this.store.query('status-page', {
			adapterOptions: { workspaceId: this.workspaceId },
		})
		this.statusPages = allStatusPages;
		this.statusPage = this.statusPages?.firstObject;
		yield this.loadServicesComponents.perform();

		yield this.fetchStatusMaintenanceDetails.perform();

	}).drop()) fetchStatusPageAndDependencies;

	@(task(function *(isPostUpsertRefresh = false) {
		this.isPostUpsertRefresh = isPostUpsertRefresh;
		try {
			// Get status maintenance details only if the maintenance window has a status page reference 
			// background refresh is triggered (applicable for status maintenance)
			if (this.maintenanceWindow?.statusPageRefId || isPostUpsertRefresh) {
				this.statusMaintenances = yield this.store.query('status-maintenance', {
					adapterOptions: {
						channel_id: this.args.model.id,
						channel_name: 'changes'
					}
				});
				this.getSortedMaintenances(this.statusMaintenances);
			}
		} finally {
			this.isPostUpsertRefresh = false;
		}
	}).drop()) fetchStatusMaintenanceDetails;

	/**
	 * Fetching status page service components
	 */
	@task(function* () {
		yield this.statusPage?.components;
	}).drop() loadServicesComponents;

	@action
	onMaintenanceUpdate() {
		if(this.maintenanceWindow?.statusPageRefId) {
			this.fetchStatusMaintenanceDetails.perform();
		}
		this.statusMaintenance = null;
	}

	@action
	onSMChange(statusMaintenanceId) {
		this.statusMaintenance = statusMaintenanceId && this.store.peekRecord('status-maintenance', statusMaintenanceId);
		if(!statusMaintenanceId && this.maintenanceWindow.id) {
			this.store.pushPayload( { 'maintenance-window':
				{ id: this.maintenanceWindow.id, status_page_ref_id: null }
			} );
		}
	}

	getSortedMaintenances() {
		this.statusMaintenances = this.statusMaintenances.toArray().sort((a, b) => {
			const aOngoing = a.status === 1;
			const bOngoing = b.status === 1;

			// Rule 1: ongoing first
			if (aOngoing !== bOngoing) {
				return aOngoing ? -1 : 1;
			}
			// Rule 2: newest created_at first
			return new Date(b.created_at) - new Date(a.created_at);
		});
	}
}

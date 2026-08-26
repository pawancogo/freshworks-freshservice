import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { later } from '@ember/runloop';
import { task } from 'ember-concurrency';
import TimeUtil from 'freshservice/utils/time-util';
import { reads } from 'macro-decorators';
import { inject as service } from '@ember/service';
import { getActualDisruptionId } from 'freshservice/utils/status-page';

export default class AppComponentsStatusPageMaintenanceComponent extends Component {
	@reads('args.statusMaintenance') statusMaintenance;
	@reads('args.statusPage') statusPage;
	@reads('args.maintenanceWindow') maintenanceWindow;
	@reads('args.changeModel') change;
	@reads('args.fromChangePage') fromChangePage;

	@service intl;
	@service flashMessages;
	@service currentUser;
	@service currentAccount;
	@service dateTimeFormats;
	@service moment;

	@tracked isDeleteMaintenanceConfirmationShown = false;
	@tracked isDeleteUpdateConfirmationShown = false;
	@tracked showEditMaintenancePane = false;
	@tracked deletedMaintenanceUpdate;
	@tracked updatesList = [];
	@tracked isEndConfirmationShown = false;

	disruptionAdapterOptions;

	constructor() {
		super(...arguments);
		if (this.fromChangePage) {
			this.disruptionAdapterOptions = {
				page_id: this.statusPage?.id,
				channel_name: 'changes',
				channel_id: this.change.id,
			};
		} else {
			this.disruptionAdapterOptions = {
				page_id: this.statusPage?.id,
				channel_name: 'maintenance-windows',
				channel_id: this.maintenanceWindow.id,
			};
		}
		this.loadServicesComponents.perform();
	}

	get queryParams() {
		return {
			...this.disruptionAdapterOptions,
			perPage: 30,
			maintenanceId: this.statusMaintenance.id,
			isMaintenanceUpdate: true
		};
	}

	get startTime() {
		return TimeUtil.formatDate(this.args.statusMaintenance.startedAt, 'MMM D, YYYY, h:mm A', this.moment)
	}

	get endTime() {
		return TimeUtil.formatDate(this.args.statusMaintenance.endedAt, 'MMM D, YYYY, h:mm A', this.moment)
	}

	get showAddUpdateLink() {
		return this.updatesList.length && this.hasUpsertPermission && !this.args.statusMaintenance.isDeleted;
	}

	get hasUpsertPermission() {
		return this.currentUser.hasAbility(
			"upsert_status_page_maintenances",
			this.args.maintenanceWindow.workspaceId
		);
	}
	// Show end maintenance button if the status is ongoing.
	get showEndMaintenance() {
		return this.args.statusMaintenance.status === 1 && this.statusMaintenance.skipAutoCloseOnEndDate;
	}

	get hasDeletePermission() {
		return this.currentUser.hasScopedAbilities(['delete_status_page_maintenances'], this.args.maintenanceWindow);
	}

	/**
	 * deleting status-maintenance record
	 */
	 @(task(function* () {
		yield this.statusMaintenance
			.destroyRecord({
				adapterOptions: {
					...this.disruptionAdapterOptions
				},
			})
			.then(() => {
				this.isDeleteMaintenanceConfirmationShown = false;
				this.flashMessages.success(
					this.intl.t('fs.status_page.schedule_maintenance.delete.success')
				);
				later(() => {
					this.args?.onScheduledMaintenanceDeleted();
				}, 1000);

			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			})
	}).drop())
	deleteStatusMaintenance;

	/**
	 * deleting status-maintenance update record
	 */
	@(task(function* () {
		yield this.deletedMaintenanceUpdate
			.destroyRecord({
				adapterOptions: {
					...this.disruptionAdapterOptions,
					maintenanceId: this.statusMaintenance.id,
					isMaintenanceUpdate: true,
				},
			})
			.then(() => {
				this.args.setReloadData(true);
				this.isDeleteUpdateConfirmationShown = false;
				this.flashMessages.success(
					this.intl.t('fs.status_page.schedule_maintenance.delete.update_delete_success')
				);
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			})
	}).drop())
	deleteStatusMaintenanceUpdate;

	/**
	 * Fetching service components for the status page
	 */
	@task(function* () {
		yield this.statusPage?.components;
	}).drop() loadServicesComponents;
	
	@action
	showDeleteConfirmation() {
		this.isDeleteMaintenanceConfirmationShown = true;
	}

	/**
	 * Status-maintenance updates delete confirmation popup
	 * @param {*} maintenanceUpdate : Used to delete particular update
	 */
	@action
	showDeleteUpdateConfirmation(maintenanceUpdate) {
		this.deletedMaintenanceUpdate = maintenanceUpdate;
		this.isDeleteUpdateConfirmationShown = true;
	}

	@action
	hideDeleteConfirmation() {
		this.isDeleteMaintenanceConfirmationShown = false;
		this.isDeleteUpdateConfirmationShown = false;
	}
	/**
	 * checkForAddUpdateLink : will be used to check updates list, based on that add update link wil be shown
	 * @param {*} updatesList : updates list
	 */
	@action
	onUpdatesLoaded(updatesList) {
		this.latestTimelineItemColor = updatesList?.content[0]?.status?.content?.color
		this.updatesList = updatesList;
	}

	@action
	onEdit(value) {
		this.showEditMaintenancePane = value
	}
	/**
	 * When editing the status page maintenance, based on the action, either close/cancel or save,
	 * @param {*} shouldCloseSidePane is Boolean
	 * On saving, onScheduleMaintenanceSaved will perform save action and close the edit side pane else will close edit the side pane.
	 */
	@action
	scheduleMaintenanceCloseOrSaveAction(shouldCloseSidePane) {
		if(shouldCloseSidePane) {
			this.args.onScheduleMaintenanceSaved(shouldCloseSidePane);
			this.showEditMaintenancePane = !shouldCloseSidePane
		}
		else {
			this.showEditMaintenancePane = shouldCloseSidePane
		}
	}

	/**
	 * Opens the incident details page in a new browser tab.
	 * @param {string} id - The incident ID to open.
	 */
	@action
	onOpenStatusPage(id) {
		const disruptionId = getActualDisruptionId(id);
		const fullUrl = `${this.statusPage.publicURL}/incidents/${disruptionId}`;
		window.open(fullUrl, '_blank', 'noopener,noreferrer');
	}


	/**
	 * Shows the end confirmation modal.
	 */
	@action
	showEndConfirmation() {
		this.isEndConfirmationShown = true;
	}

	/**
	 * Hides the end confirmation modal and closes the schedule maintenance form.
	 */
	@action
	hideEndConfirmation() {
		this.isEndConfirmationShown = false;
		this.args.closeScheduleMaintenanceForm();
	}
}

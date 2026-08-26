import Component from '@glimmer/component';
import { tracked, cached } from '@glimmer/tracking';

import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';

import TimeUtil from 'freshservice/utils/time-util';
import { MAINTENANCE_STATUS } from 'freshservice/constants/admin/status-page/common';

export default class ModuleChangesDetailsStatusPageWidgetComponent extends Component {
	@service intl;
	@service store;
	@service moment;
	@service currentUser;
	@service dateTimeFormats;
	
	@tracked reloadData = false;
	@tracked isSMWithoutMW = false;
	@tracked isBackButtonShown = false;

	@tracked maintenanceWindowModelForForm = null;
	@tracked statusMaintenanceModelForForm = null;
	@tracked statusMaintenanceUpdate = null;
	
	@tracked isSMCreateModalOpen = false;
	@tracked isSMDetailsModalOpen = false;
	@tracked isSMUpdateModalOpen = false;

	@tracked isDisruptionListOpen = false;
	@tracked isStatusPagesOpen = false;
	@tracked disruptionListMode = 'details';
	@tracked selectedStatusPage = null;


	@reads('args.maintenanceWindow') maintenanceWindow;
	@reads('args.permissions') permissions;
	@reads('args.statusPages') statusPages;
	@reads('args.statusMaintenances') statusMaintenances;

	@tracked selectedStatusMaintenance = null;

	get statusMaintenanceExists() {
		return this.statusMaintenances?.length > 0;
	}

	get statusPage() {
		if (
			!this.statusPages ||
			this.statusPages.length === 0 ||
			!this.selectedStatusMaintenance
		) {
			return null;
		}

		const statusPageId = this.selectedStatusMaintenance.statusPageId;

		// When the relationship is loaded, find the matching page; otherwise fall
		// back to the first page (where the statusPage relationship hasn't been populated yet).
		if (statusPageId) {
			return this.statusPages.findBy('id', String(statusPageId)) ?? this.statusPages.firstObject ?? null;
		}

		return this.statusPages.firstObject ?? null;
	}
	
	@cached
	get disruptions() {
		return (this.statusMaintenances || []).map(maintenance => {
			return {
				item: maintenance,
				humanDisplayId: maintenance.humanDisplayId,
				title: maintenance.statusPage?.get('name') || '',
				name: maintenance.title,
				dateInfo: this.getMaintenanceDateInfo(maintenance),
				statusDetails: maintenance.statusDetails || { statusClass: '', labelKey: '' }
			};
		});
	}


	@cached
	get widgetConfig() {
		return {
			publishBtnText: this.intl.t('fs.changes.maintenance_window.publish_maintenance'),
			publishBtnTooltipText: this.intl.t('fs.changes.maintenance_window.publish_maintenance_limit_reached_tooltip_text'),
			isLimitReached: this.isLimitReached,
			hasUpsertPermission: this.canUpsertStatusPageMaintenance || this.canUpsertChangeStatusPageMaintenance,
			hasDisruptionsToUpdate: this.maintenancesNotCompleted?.length > 0,
			emptyStateMessage: this.intl.t(
				'fs.changes.maintenance_window.publish_message',
				{ change_window: this.args.summaryFieldLabels.change_window }
			),
		};
	}

	get maintenancesNotCompleted() {
		if (this.statusMaintenances?.length) {
			return this.statusMaintenances.filter(m => m.status !== MAINTENANCE_STATUS.COMPLETED);
		}
		return [];
	}

	get isLimitReached() {
		return this.statusMaintenances?.length >= this.statusPages?.length;
	}


	get statusPagesWithoutMaintenance() {
		if (!this.statusPages) return [];
		if (this.statusMaintenances?.length) {
			const statusPageIdsWithMaintenaces = this.statusMaintenances.mapBy('statusPageId');
			return this.statusPages.filter(sp => !statusPageIdsWithMaintenaces.includes(String(sp.id)));
		}
		return this.statusPages;
	}

	get canUpsertStatusPageMaintenance() {
		return this.currentUser.hasAbility(
			"upsert_status_page_maintenances",
			this.args.model.workspaceId
		);
	}

	get canUpsertChangeStatusPageMaintenance() {
		return this.currentUser.hasScopedAbilities(
			["upsert_change_status_page_maintenances"],
			this.args.model
		);
	}
	
	get canDeleteChangeStatusPageMaintenance() {
		return this.currentUser.hasScopedAbilities(['delete_change_status_page_maintenances'], this.args.model);
	}

	get mwFieldEditableState() {
		return this.args.mwFieldState.editable || this.canUpsertChangeStatusPageMaintenance;
	}

	// To show publish maintenance window in an enabled or disabled state
	get showStatusMaintenancePublish() {
		return (
			this.canUpsertStatusPageMaintenance ||
			((this.canUpsertChangeStatusPageMaintenance &&
				(this.permissions.canCreate || this.permissions.canEdit)) || this.canUpsertChangeStatusPageMaintenance)
		);
	}

	// To show status page widget in change page
	get canShowStatusWidget() {
		return (this.statusMaintenanceExists || this.showStatusMaintenancePublish || this.permissions?.canView) && this.statusPages?.length > 0;
	}

	// To include the disabled state of the publish maintenance window 
	get isAddSMDisabled() {
		return !(this.maintenanceWindow || this.canUpsertStatusPageMaintenance);
	}

	openCreateModal() {
		const mwModel = this.maintenanceWindow || this.store.createRecord('maintenance-window');
		const smModel = this.store.createRecord('status-maintenance', {
			maintenanceWindow: mwModel
		});
		
		this.maintenanceWindowModelForForm = mwModel;
		this.statusMaintenanceModelForForm = smModel;
		this.isSMWithoutMW = mwModel.isNew;
		this.isSMCreateModalOpen = true;
	}

	getMaintenanceDateInfo(maintenance) {
		const isPublished = this.moment.moment(maintenance.createdAt).isSame(this.moment.moment(maintenance.updatedAt));
		const publishedText = isPublished ? this.intl.t('fs.common.published_on') : this.intl.t('fs.common.updated_on');
		const dateText = TimeUtil.formatDate(maintenance.updatedAt, this.dateTimeFormats.getFormat['dateTimeAtWithoutDayFormatted'], this.moment);
		return `${publishedText} ${dateText}`;
	}

	@action
	showDisruptionsListForDetails() {
		this.disruptionListMode = 'details';
		this.isDisruptionListOpen = true;
	}

	@action
	showDisruptionsListForUpdate() {
		this.disruptionListMode = 'update';
		this.isDisruptionListOpen = true;
	}


	@action
	onDisruptionSelect(selectedMaintenance) {
		this.selectedStatusMaintenance = selectedMaintenance;
		if (this.disruptionListMode === 'details') {
			this.openStatusDetailsModal(selectedMaintenance);
		} else {
			this.showUpdateForm(false);
		}
	}

	@action
	showStatusPagesList() {
		this.isStatusPagesOpen = true;
	}

	@action
	showMaintenanceForm(statusPage) {
		this.selectedStatusPage = statusPage;
		this.openCreateModal();
	}

	@action
	setReloadData(isReload) {
		this.reloadData = isReload;
	}

	@action
	showUpdateForm(shouldShowBackButton) {
		shouldShowBackButton && (this.isBackButtonShown = shouldShowBackButton);
		this.statusMaintenanceUpdate = this.store.createRecord('status-update', {
			postedOn: this.moment.moment().startOf('minute').toDate(),
		});
		this.isSMDetailsModalOpen = false;
		this.isSMUpdateModalOpen = true;
	}

	@action
	openStatusDetailsModal(selectedMaintenance) {
		this.selectedStatusMaintenance = selectedMaintenance;
		this.statusMaintenanceModelForForm = selectedMaintenance;
		this.isSMDetailsModalOpen = true;
	}

	@action
	onScheduleMaintenanceSubmit() {
		if(this.isSMWithoutMW) this.args.afterMwUpdate?.();
		this.args.onSMChange(this.statusMaintenanceModelForForm?.id || null);
		this.isSMCreateModalOpen = false;
		this.args.fetchStatusMaintenanceDetails.perform(true).then(() => {
			if (this.statusPagesWithoutMaintenance.length === 0) {
				this.closeStatusPagesModal();
			}
		});
	}

	@action
	onSMUpdateAdded() {
		this.isSMUpdateModalOpen = false;
		this.isSMDetailsModalOpen = true;
	}

	@action
	closeSMUpdateForm() {
		this.isSMUpdateModalOpen = false;
		if(this.isBackButtonShown) {
			this.isSMDetailsModalOpen = true;
			this.isBackButtonShown = false;
		}
	}

	@action
	onSMDelete() {
		this.args.fetchStatusMaintenanceDetails.perform(true).then(() => {
			if (this.statusMaintenances?.length === 0) {
				this.closeDisruptionsList();
			}
		});
		this.selectedStatusMaintenance = null;
		this.args.onSMChange(null);
		this.isSMDetailsModalOpen = false;
	}

	@action
	closeDisruptionsList() {
		this.isDisruptionListOpen = false;
	}

	@action
	closeStatusPagesModal() {
		this.isStatusPagesOpen = false;
	}

	@action
	closeMaintenanceForm() {
		this.isSMCreateModalOpen = false;
		this.selectedStatusPage = null;
		this.statusMaintenanceModelForForm = null;
	}

	@action
	closeMaintenanceDetailsForm() {
		this.isSMDetailsModalOpen = false;
	}
	/**
	 * If back link is clicked, it will keep maintenance details modal open
	 * else, if cancel btn is clicked, it will close both form and incident details
	 * @param {*} shouldCloseMaintenanceDetails
	 */
	@action
	closeMaintenanceUpdateForm(shouldCloseMaintenanceDetails) {
		this.isSMUpdateModalOpen = false;
		if (!shouldCloseMaintenanceDetails) {
			this.isSMDetailsModalOpen = true;
		} else {
			this.closeMaintenanceDetailsForm();
		}
	}
}

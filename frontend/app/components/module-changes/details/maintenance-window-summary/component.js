import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action, set } from '@ember/object';
import { inject as service } from '@ember/service';

import { task } from 'ember-concurrency';
import { next } from '@ember/runloop';

import FieldState from 'freshservice/Class/field-state';

import TimeUtil from 'freshservice/utils/time-util';
import { handleTicketFormSubmitFailure } from 'freshservice/utils/ticket-details-util';

const MAINTENANCE_WINDOW_FIELD = () => {
	return {
		defaultField: true,
		name: 'change_window_id', 					 // name in BR
		fieldName: 'change_window',
		stateType: 'maintenance-window',
		modelPropertyPath: 'changeWindowId', // name in model
		fieldState: new FieldState(),
		fieldNameForCLC: 'change_window_id'  // name to match with br fieldState
	}
};

export default class ModuleChangesDetailsMaintenanceWindowSummaryComponent extends Component {
	@service intl;
	@service fetch;
	@service store;
	@service moment;
	@service moduleFields;
	@service flashMessages;
	@service propertyForm;
	@service dateTimeFormats;
	@service currentUser;
	@service currentAccount;
	@service('changes') changesService;

	@tracked isMaintenanceAssociateModalOpen = false;
	@tracked isMaintenanceDissociateModalOpen = false;
	@tracked maintenanceWindowField = {};

	maintenanceWindowNewUrl = `${window.location.origin}/itil/maintenance_windows`;

	get model() {
		return this.args.model;
	}

	get matchingWindows() {
		return this.args.matchingWindows || [];
	}

	get moduleName() {
		return this.args.moduleConfig.module;
	}

	get maintenanceWindowName() {
		return this.model.maintenanceWindow?.name;
	}

	get modalTriggerId() {
		return this.hasMaintenanceWindow ? '#edit-maintenance-window' : '#add-maintenance-window';
	}

	get hasWindowMismatch() {
		return !this.matchingWindows.find(({ id }) => +this.args.currentEntity.changeWindowId === +id);
	}

	get canShowAlertSuppression() {
		return this.currentAccount.isAMSEnabledWorkspace(this.model.workspaceId) && this.model.maintenanceWindow.alertSuppression;
	}

	get isChangeWindowNotUpdated() {
		return this.args.currentEntity.changeWindowId === this.model.changeWindowId;
	}

	get hasMaintenanceWindow() {
		return this.args.currentEntity.changeWindowId;
	}

	// To check if agent can associate or edit the MW in change
	get canEditMaintenance() {
		return !this.args.isCompletedItem && !this.args.isInvalidEntity && this.args.editPermission;
	}

	get canUpsertChangeStatusPageMaintenance() {
		return this.currentUser.hasScopedAbilities(
			["upsert_change_status_page_maintenances"],
			this.model
		);
	}

	get fieldState() {
		if (!this.canEditMaintenance) {
			this.setFieldStateForClosedStatus();
		}
		return this.maintenanceWindowField.fieldState;
	}

	get windowDurationText() {
		const startTime = TimeUtil.formatDate(this.model.maintenanceWindow.startTime, this.dateTimeFormats.getFormat['dateTimeAtWithoutDayFormattedAt'], this.moment);
		const endTime = TimeUtil.formatDate(this.model.maintenanceWindow.endTime, this.dateTimeFormats.getFormat['dateTimeAtWithoutDayFormattedAt'], this.moment);
		return this.intl.t('fs.common.duration', {
			start_time: startTime,
			end_time: endTime
		})
	}

	get showEmptyMwText() {
		return !(this.canEditMaintenance || this.canUpsertChangeStatusPageMaintenance);
	}



	constructor() {
		super(...arguments);

		this.loadAndUpdateMatchingWindowsTask.perform();

		this.prepareFieldState();

		// Re-trigger BR execution once, as there is a possibility that this component may load late in the page
		next(() => this.propertyForm.triggerBrExecution());
	}

	async prepareFieldState() {
		// 1. Create field object
		this.maintenanceWindowField = MAINTENANCE_WINDOW_FIELD();

		// 2. Set initial state during render
		let isEditable = this.canEditMaintenance;
		this.maintenanceWindowField.fieldState.editable = isEditable;
		this.maintenanceWindowField.editable = isEditable;

		// 3. Update reference on service, to receive the updates made by BR
		this.saveFieldReference(this.maintenanceWindowField);

		this.changesService['maintenanceWindowField'] = [this.maintenanceWindowField];
	}

	focusRedirectToBtn(selector) {
		(window.keyboardUser) && next(() => document.querySelector(selector)?.focus());
	}

	@(task(function * loadAndUpdateMatchingWindowsTask() {
		const updatedMatchWindow = yield this.changesService.loadMatchingWindowsTask.perform(this.args.currentEntity, this.args.maintenanceLoadFailure);
		this.args.updateMatchingWindows(updatedMatchWindow);
	}).drop()) loadAndUpdateMatchingWindowsTask;

	@(task(function * clearMaintenanceWindowTask() {
		let successMsg;
		set(this.model, 'changeWindowId', null);
		successMsg = this.intl.t('fs.changes.maintenance_window.removed', {
			change_window: this.args.summaryFieldLabels.change_window
		});

		yield this.model.updateChangeWindow().then((resp) => {
			this.store.pushPayload(resp);
			this.flashMessages.success(successMsg);

			this.args.updateCurrentEntity();
			this.propertyForm.triggerBrExecution(); // Retrigger to check mw value presence BR condition

			this.closeDissociateMaintenanceModal();
			this.focusRedirectToBtn('#add-maintenance-window');
			this.args.afterMaintenanceUpdate?.();
		})
		.catch((errorResponse) => {
			// Rollback the changeWindowId when remove fails
			set(this.model, 'changeWindowId', this.args.currentEntity.changeWindowId);

			return handleTicketFormSubmitFailure({
				flashMessages: this.flashMessages,
				intl: this.intl,
				errorResponse,
				statusName: this.model['selectedStatusName']?.toLowerCase(),
				moduleName: this.moduleName,
				formFieldsHash: this.moduleFields?.changeFormFieldHash,
				changeLifecycleNavigation: this.args.changeLifecycleNavigation
			});
		});
	}).drop()) clearMaintenanceWindowTask;

	// Saves the reference of the field to the service to receive the updates made by BR
	saveFieldReference(mwField) {
		this.changesService.dynamicNFSFields?.setDynamicNFSFieldValue(mwField);
	}

	// If change is closed, Invalid and Required state should be reverter since Maintenance window will be in readonly state in closed change
	setFieldStateForClosedStatus() {
		this.maintenanceWindowField.fieldState['required'] = false;
		this.maintenanceWindowField.fieldState['inValid'] = false;
	}

	@action
	openAssociateMaintenanceModal() {
		this.isMaintenanceAssociateModalOpen = true;
	}

	@action
	openDissociateMaintenanceModal() {
		this.isMaintenanceDissociateModalOpen = true;
	}

	@action
	closeDissociateMaintenanceModal() {
		this.isMaintenanceDissociateModalOpen = false;
	}

	@action
	closeCb() {
		if(!this.isChangeWindowNotUpdated) {
			set(this.model, 'changeWindowId', this.args.currentEntity.changeWindowId);
		}
		this.isMaintenanceAssociateModalOpen = false;
	}

	@action
	onAssociateSuccess() {
		this.args.updateCurrentEntity();
		this.propertyForm.triggerBrExecution(); // Retrigger to check mw value presence BR condition

		this.closeCb();
		this.focusRedirectToBtn('#remove-maintenance-window');
		this.args.afterMaintenanceUpdate?.();
	}
}

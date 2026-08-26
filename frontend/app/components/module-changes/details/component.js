import TCPRDetailsComponent from 'freshservice/Class/components/tcpr/details';

import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action, setProperties } from '@ember/object';
import { run } from '@ember/runloop';

import { isObjectEmpty, getStickyTopOffset } from 'freshservice/utils/common';
import { DEFAULT_ENTITY_FIELD_CONFIG } from 'freshservice/constants/common/form-field-configs/details/default';
import { CHANGE_EXCLUDED_FIELDS, CHANGE_DETAILS_FIELDS_MAP, CHANGE_DETAILS_PROPERTY_FORM } from 'freshservice/constants/changes/change-property';

import { ASSET_COLLISION_URL_CHANGE_DETAILS } from 'freshservice/constants/changes/common';
import { PLANNING_FIELD_TYPES, MODULE_CONFIG, DEFAULT_LABEL_FOR_READABLE_FIELDS } from 'freshservice/constants/changes/module-config';
import { LIFECYCLE_AND_TAB, LIFECYCLE_AND_WIDGET } from 'freshservice/constants/lifecycle-handler';
import { RESOLVED_STATUSES } from 'freshservice/constants/changes/summary-constants';

import { generateAssociationsConfig, generateAssociationsPermissions, fieldsCopyFromParent } from 'freshservice/constants/changes/associations';
import { handleTicketFormSubmitFailure } from 'freshservice/utils/ticket-details-util';
import TimeUtil from 'freshservice/utils/time-util';
import { prepareErrorHandlingForFetch } from 'freshservice/utils/common';
import translatePaths from 'freshservice/utils/translate-path-value';
import { APPROVAL_ID_BY_KEY } from 'freshservice/constants/common/approvals';

export default class ModuleChangeDetailsComponent extends TCPRDetailsComponent {
	planningFields = PLANNING_FIELD_TYPES;

	@service moment;
	@service currentAccount;
	@service dateTimeFormats;
	@service intl;

	@service('changes') changesService;
	@service('module-fields') moduleFieldsService;
	@service('sockets.tcpr-details-rts-setup') rtsSetup;

	// lifecycle
	@tracked statusList = [];
	@tracked lifecycle;
	@tracked propertyDirtyChanges = {};

	// currentEntity is used to store the current saved state of change can be used across change details and BR
	@tracked currentEntity;

	// common storage for matching maintenance windows shared across and change details and BR if needed
	@tracked matchingWindows;

	@tracked isLifecycleHasDeletedStatus = false;
	@tracked defaultFieldsWithCustomLabel = null;		// after fields are fetched this is populated
	@tracked assetCollisionResult;
	@tracked toggleAssetCollisionModal = false;

	hasChangeRiskManagementFeature = this.currentAccount.hasTempFeature('itsm_change_risk_mgmt');

	get lifeCycleLoaded() {
		return !this.getLifeCycleTask.isRunning && !this.isFormFieldsLoading;
	}

	get hasStatusPageFeature() {
		return this.currentAccount.hasFeature('status_page');
	}

	get isCustomLabelLoading() {
		return this.hasChangeFieldsRenameFlag  && this.isFormFieldsLoading;
	}

	get maintenanceWindowFieldState() {
		return this.changesService.dynamicNFSFields.fields['change_window_id']?.fieldState;
	}

	/**
	 *
	 * @override options in parent class
	 *
	 */
	get options() {
		return {
			resetEditorType: this.resetEditorType,
			openEditorType: this.openEditorType,
			isDependenciesLoading: this.getLifeCycleTask.isRunning || this.fetchPlanningFields.isRunning || this.isFormFieldsLoading
		}
	}

	get notificationOptions() {
		return {
			'approvals': {
				pendingNotification: this.hasSelfApproval
			}
		}
	}

	get hasSelfApproval() {
		let approval = this.store.peekAll('approval')
			.filter(approval => (approval.changeId == this.model.displayId &&
				approval.memberId === this.currentUser.userId &&
				approval.status?.id === APPROVAL_ID_BY_KEY['requested']))?.[0];
		return approval ? true : false;
	}

	get showCABMeeting() {
		let params = this.router?.currentRoute?.queryParams;
		let meetingId = params?.meeting_id;
		return meetingId && this.model.cabMeetingIds?.includes(+meetingId);
	}

	get lcLockedFields() {
		return this.changesService?.fieldsToLockByLifecycle?.map(x => x.name) || [];
	}

	get lcMandatedFields() {
		return this.changesService?.fieldsToMandateByLifecycle?.map(x => x.name) || [];
	}

	get hasChangeFieldsRenameFlag() {
		return this.currentAccount.hasTempFeature('change_fields_rename');
	}

	get stickyTop() {
		return getStickyTopOffset();
	}

	get breadcrumbs() {
		return  [
			{
			  title: this.intl.t("fs.modules.changes"),
			  testId: 'module-changes-title',
			  linkToPjax: {
				transitionTo: {
				  name: "changes.view.index",
				},
			  },
			},
			{
				title: this.entityHumanDisplayId,
				testId: 'module-changes-details-title'
			}
		];
	}

	initRTS() {
		// second param (reuseExistingInstance) is true, since RTS init triggered from route itself
		this.rtsSetup.initializeRTSConnection(this.model.displayId, {
			skipAutoRefresh: this.model.archived,
			reuseInstanceIfExisting: true,
			moduleName: this.moduleConfig.module
		});

		this.router.on('routeWillChange', this.rtsSetup.resetTCPRDetails);
		window.addEventListener('beforeunload', this.destroyRTS);
	}

	@action
	afterSubmitCallback({ changedAttributes }) {
		super.afterSubmitCallback();
		// update lifecycle if changeType changes
		if('changeType' in changedAttributes) {
			this.statusList = this.lifecycle?.stateList || [];
		}

		// On moving to/moving from Closed status, elements state to be updated - hidden,disabled/shown,enabled
		// [Eg: Maintenance window buttons, Approval Approve/Reject buttons]
		// All pending approvals need to be cancelled on moving to closed status, hence refreshing route to update approval list
		if('status' in changedAttributes) {
			let changedAttrHasResolvedStatus = changedAttributes['status'].some(status => RESOLVED_STATUSES.includes(status));
			if (changedAttrHasResolvedStatus) {
				this.refreshModel();
			}
		}
	}

	@action
	destroyRTS(shouldCloseSocket = true) {
		try {
			this.rtsSetup.closeRTSConnection(shouldCloseSocket);
			this.router.off('routeWillChange', this.rtsSetup.resetTCPRDetails);
			window.removeEventListener('beforeunload', this.destroyRTS);
		} catch(error) {
			/* eslint-disable no-console */
			console.error("Destroy RTS ERROR:", error.message);
		}
	}

	constructor() {
		const opts = {
			moduleConfig: MODULE_CONFIG,
			abilities: {
				canView: ['view_changes'],
				canPerformBulkAction: ['edit_changes', 'delete_changes'],
				canEdit: ['edit_changes'],
				canDelete: ['delete_changes'],
				canCreateAndUpdateView: ['view_changes'],
			},
			scopedAbilities: {},
			options: {
				exportUnsupportedViews: ['deleted'],
				bannerSupportedViews: ['deleted'],
				tablePaddingRequiredViews: ['deleted'],
				generateAssociationsConfig: generateAssociationsConfig,
				generateAssociationsPermissions: generateAssociationsPermissions,
				fieldsCopyFromParent: fieldsCopyFromParent
			},
			formConstants: {
				excludedFields: CHANGE_EXCLUDED_FIELDS,
				fieldsMap: CHANGE_DETAILS_FIELDS_MAP,
				fieldConfig: DEFAULT_ENTITY_FIELD_CONFIG,
				formType: CHANGE_DETAILS_PROPERTY_FORM,
				allowRenderLikeSIC: false
			},
		};

		super(opts, ...arguments);
		this.setupDefaultLabels();
		this.updateCurrentEntity();
		this.initRTS();
		this.loadFormDependenciesTask.perform();
	}

	get isInvalidEntity() {
		return this.modelState.isDeleted;
	}

	get isCompletedItem() {
		return RESOLVED_STATUSES.includes(this.model.currentStatus);
	}

	get getDueByInfo() {
		return (
		this.model.stats?.stopped_since
			? TimeUtil.getRelativeDateFromNow(this.model.stats.stopped_since, this.moment)
			: TimeUtil.formatDate(this.model.currentDueBy, this.dateTimeFormats.getFormat['dateTimeWithoutSecsAt'], this.moment)
		);
	}

	@action
	setupDefaultLabels() {
		this.defaultFieldsWithCustomLabel = translatePaths(DEFAULT_LABEL_FOR_READABLE_FIELDS, this.intl);
	}

	@action
	updateDefaultFieldWithCustomLabels() {
		if(this.hasChangeFieldsRenameFlag) {
			const translatedDefaultValues = this.defaultFieldsWithCustomLabel;
			const customLabels = {};

			for(const [key, value] of Object.entries(translatedDefaultValues)) {
				const resultLabel = this.moduleFieldsService.changeFormFieldHash?.[key]?.label || value;
				customLabels[key] = resultLabel;
			}

			this.defaultFieldsWithCustomLabel = customLabels;
		}
	}

	@action
	afterFieldsFetchedCallback() {
		super.afterFieldsFetchedCallback();

		this.updateDefaultFieldWithCustomLabels();
	}

	@action
	async beforeChangePropertyUpdate(modelSchema) {
		// If change type is non mandated in field manager, null value can be set to it.
		//  To avoid that, form update is restricted till change type is filled
		if (!modelSchema.changeType) {
			this.flashMessages.danger(this.intl.t('fs.changes.errors.change_type_empty_for_update'));
			return false;
		}

		// Check for asset collision before updating change property form
		let changedAttributes = Object.keys(modelSchema.changedAttributes());
		let hasPlannedDatesChanged = changedAttributes.includes('plannedStartDate') || changedAttributes.includes('plannedEndDate');
		let associatedAssetsCount = this.tabCount['assets'];

		// If planning dates are not changed, dont check for asset collision
		if(hasPlannedDatesChanged) {
			try {
				this.assetCollisionResult = await this.changesService.handleAssetCollision(modelSchema, MODULE_CONFIG.module, associatedAssetsCount, ASSET_COLLISION_URL_CHANGE_DETAILS);

				if (this.assetCollisionResult?.collision) {
					this.toggleAssetCollisionModal = true;
				} else {
					this.changesService.triggerChangeSaveFromAssetCollision();
				}
			} catch (error) {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			}
		} else {
			this.changesService.triggerChangeSaveFromAssetCollision();
		}
	}

	@action
	triggerSaveFromAssetCollision() {
		this.toggleAssetCollisionModal = false;
		this.changesService.triggerChangeSaveFromAssetCollision();
	}

	@action
	changeLifecycleNavigation(error_code) {
		const targetTab = LIFECYCLE_AND_TAB[error_code];
		if (targetTab) {
			if (this.currentTabName !== targetTab) {
				this.updateTabPaneFn(targetTab);
			}
		} else {
			const targetWidget = LIFECYCLE_AND_WIDGET[error_code];
			if (targetWidget) {
				this.widgetsSidebar.triggerWidgetIcon({ widgetId:targetWidget });
			}
		}
	}

	@action
	afterChangePropertyUpdated({ changedAttributes }) {
		this.afterSubmitCallback({ changedAttributes });
		this.maintenanceWindowUpdateCb();
	}

	@action
	maintenanceWindowUpdateCb() {
		this.updateCurrentEntity();

		if(this.model.maintenanceWindowId)
			this.changesService.loadMatchingWindowsTask
				.perform(this.currentEntity, this.maintenanceLoadFailure)
				.then(this.updateMatchingWindows);
	}

	@action
	updateCurrentEntity() {
		this.currentEntity = this.model.toJSON();
	}

	@action
	updateMatchingWindows(updatedMatchingWindows) {
		this.matchingWindows = updatedMatchingWindows;
	}

	@action
	maintenanceLoadFailure(errorResponse) {
		const errorResponseForFetch = prepareErrorHandlingForFetch(errorResponse);

		handleTicketFormSubmitFailure({
			flashMessages: this.flashMessages,
			intl: this.intl, errorResponse: errorResponseForFetch,
			statusName: this.model['selectedStatusName']?.toLowerCase(),
			formFieldsHash: this.moduleFieldsService?.changeFormFieldHash,
			moduleName: this.moduleConfig.module
		});
	}

	// Used by {Auto refresh, Move workspace, Delete, property update} - success callbacks
	@action
	refreshModel() {
		const modelsToUnload = ['associated-asset', 'approval', 'time-entry', 'release'];
		modelsToUnload.forEach(modelName => {
			let models = this.store.peekAll(modelName);
			models.forEach(model => model.unloadRecord());
		});

		super.refreshModel();
	}

	// We are rollback-ing changes in property form on opening edit side modal
	// Since, CLC validation happens for both property form and edit form together in backend, this behavior will lead to data loss for change lifecycle.
	// Eg: Change some fields in property form, On update its found out through API response that few of edit side modal fields are not filled. On opening edit side modal to fill the necessary fields, changes made in property form will be lost.
	// To avoid above case, we are keeping a copy of modal with entity's dirty change before opening edit side modal and update property form with this copy on closing side modal.
	@action
	beforeEditFormOpen(modelObject) {
		if (modelObject.hasDirtyAttributes || modelObject.hasCustomFieldDirtyChanges) {
			let modelDirtyObject = modelObject.changedAttributes();
			if (modelObject.hasDirtyAttributes && !isObjectEmpty(modelDirtyObject)) {
				Object.entries(modelDirtyObject).map(([key, value]) => {
					return this.propertyDirtyChanges[key] = value[1]
				});
			}

			if (modelObject.hasCustomFieldDirtyChanges) {
				this.propertyDirtyChanges['customFields'] = modelObject.customFields;
			}
		}
	}

	@action
	afterEditFormClose({ isDepartmentChanged }) {
		if (!isObjectEmpty(this.propertyDirtyChanges)) {
			// Department field is present in both edit form and property form.
			// If department field is updated in edit form, same should be updated in property form too
			if (isDepartmentChanged) {
				this.propertyDirtyChanges['departmentId'] = this.model.departmentId;
			}
			setProperties(this.model, this.propertyDirtyChanges);
		}
		// Reset after model update
		this.propertyDirtyChanges = {};
	}

	// Task for settig up dependencies for form.
	@(task(function * loadFormDependenciesTask() {
		if(this.model?.stateFlowId) {
			yield this.getLifeCycleTask.perform({
				adapterOptions: {
					workspaceId: this.model.workspaceId
				}
			});
		}
	}).drop()) loadFormDependenciesTask;

	// The lifecycle is used to fetch choices for particular choices if a particular life cycle is enabled
	@task(function* getLifeCycleTask(opts = {}, id) {
		try {
			this.lifecycle = yield this.store.findRecord('change-lifecycle', id || this.model?.stateFlowId, opts);

			// If any of the status present in lifecycle configuration is deleted from field manager,
			// change details page has to be transitioned to list as CLC for this change will not work as intended
			this.isLifecycleHasDeletedStatus = this.lifecycle?.stateList?.some(({ value }) => value === null);
			if (this.isLifecycleHasDeletedStatus) {
				// Adding run.later since list route needs some delay to add saved filter data in list route's afterModel
				run.later(() => {
					this.flashMessages.danger(this.intl.t('fs.changes.errors.deleted_status_in_lifecycle'));
					this.router.transitionTo(`${MODULE_CONFIG.modulePlural}.view`);
				}, 1000);
			}

			// init
			if(!this.statusList.length) {
				this.statusList = this.lifecycle?.stateList || [];
			}
		} catch {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).restartable() getLifeCycleTask;

	@action
	onLifecycleDataUpdate(updatedLifecycleData) {
		this.lifecycle = updatedLifecycleData;
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.destroyRTS();
	}
}

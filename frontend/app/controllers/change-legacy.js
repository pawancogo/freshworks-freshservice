import Controller from '@ember/controller';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import moment from 'moment';
import { IFRAME_EVENTS, IFRAME_CHANNEL_LIST } from 'freshservice/constants/iframe';
import { CHANNEL_TYPES, STATUS_MAINTENANCE_STATUS_CLASS_MAP, STATUS_MAINTENANCE_STATUS_MAP } from 'freshservice/constants/admin/status-page/maintenance';
import { DEFAULT_LABEL_FOR_READABLE_FIELDS } from '../constants/changes/module-config';
import translatePaths from 'freshservice/utils/translate-path-value';
//TODO:ITOM:SM: Extend schedule maintenance controller to remove the redundant code
export default class ChangeLegacyController extends Controller {
	@service iframe;
	@service store;
	@service intl;
	@service router;
	@service currentUser;
	@service('module-fields') moduleFieldsService;
	@service('sockets.change-details-rts') changeDetailsRts;

	@tracked isScheduleMaintenanceCreateModalOpen = false;
	@tracked isScheduleMaintenanceDetailsModalOpen = false;
	@tracked isScheduleMaintenanceUpdateModalOpen = false;
	@tracked isAssociateMaintenanceWindowOpen = false;
	@tracked reloadData = false;
	@tracked isSMWithoutMW = false;
	@tracked statusMaintenance;
	@tracked maintenanceWindow;
	@tracked statusMaintenanceUpdate;
	@tracked defaultFieldsWithCustomLabel;

	constructor() {
		super(...arguments);
		this.iframe.registerIframeEvent(IFRAME_CHANNEL_LIST.SCHEDULE_MAINTENANCE, {
			[IFRAME_EVENTS.OPEN]: this.handleIFrameEvents,
			[IFRAME_EVENTS.UPDATED]: this.handleIFrameEvents
		});
		this.router.on('routeDidChange', this, this.onRouteChange);
		this.initRTS();
	}

	get canUpsertChangeStatusPageMaintenance() {
		return this.currentUser.hasScopedAbilities(
			['upsert_change_status_page_maintenances'],
			this.model
		);
	}

	initRTS() {
		this.changeDetailsRts.initializeRTSConnection({ reuseInstanceIfExisting: true });
		window.addEventListener('beforeunload', this.beforeUnloadListener);
	}

	/**
	 * Setting custom field labels
	 */
	customLabelsFields() {
		const translatedDefaultValues = translatePaths(DEFAULT_LABEL_FOR_READABLE_FIELDS, this.intl);
		const customLabels = {};

		for(const [key, value] of Object.entries(translatedDefaultValues)) {
			const resultLabel = this.moduleFieldsService.changeFormFieldHash?.[key]?.label || value;
			customLabels[key] = resultLabel;
		}
		this.defaultFieldsWithCustomLabel = customLabels;
	}

	@action
	onRouteChange() {
		this.iframe.triggerEvent(IFRAME_EVENTS.COMPONENT_LOADED);
	}

	/**
	 *
	 * This action will be called when maintenance is published successfully
	 * and it will trigger the iframe update event and then close the modal
	 * @param {*} shouldIFrameConnectionOpen is Boolean, used to show or hide the status maintenance details page
	 */
	@action
	async onScheduleMaintenanceSubmit(shouldIFrameConnectionOpen) {
		let data = {
			statusMaintenanceId: this.statusMaintenance.id,
			statusMaintenanceDisplayId: this.statusMaintenance.humanDisplayId,
			statusMaintenancetitle: this.statusMaintenance.title,
			statusMaintenanceCreatedOn: this.statusMaintenance.createdAt,
			statusMaintenanceUpdatedOn: this.statusMaintenance.updatedAt,
			statusMaintenanceStatus: this.intl.t(STATUS_MAINTENANCE_STATUS_MAP[this.statusMaintenance.status]),
			statusMaintenanceStatusClass: STATUS_MAINTENANCE_STATUS_CLASS_MAP[this.statusMaintenance.status]
		};
		if(this.isSMWithoutMW) {
			data = {
				...data,
				id: this.maintenanceWindow.id,
				name: this.maintenanceWindow.name,
				startTime: this.maintenanceWindow.startTime,
				endTime: this.maintenanceWindow.endTime
			};
		}
		this.iframe.triggerEvent(IFRAME_EVENTS.UPDATED, {
			channelType: CHANNEL_TYPES.SCHEDULE_MAINTENANCE_CREATE,
			data
		});
		this.closeScheduleMaintenanceForm(shouldIFrameConnectionOpen);
	}

	/**
	 *
	 * This action will be called when maintenance window is associated to the change successfully
	 * and it will trigger the iframe update event and then close the modal
	 */
	@action
	onAssociateMaintenanceWindow(maintenanceWindow) {
		this.iframe.triggerEvent(IFRAME_EVENTS.UPDATED, {
			channelType: CHANNEL_TYPES.ASSOCIATE_MAINTENANCE_WINDOW,
			maintenanceWindow: {
				id: maintenanceWindow.id,
				name: maintenanceWindow.name,
				startTime: maintenanceWindow.startTime,
				endTime: maintenanceWindow.endTime,
				statusPageRefId: maintenanceWindow.statusPageRefId
			}
		});
		this.closeScheduleMaintenanceForm();
	}

	/**
	 *
	 * This action will be called when schedule maintenance deleted successfully
	 * and it will trigger the iframe update event and then close the modal
	 */
	@action
	onScheduledMaintenanceDeleted()	{
		this.iframe.triggerEvent(IFRAME_EVENTS.UPDATED, {
			channelType: CHANNEL_TYPES.SCHEDULE_MAINTENANCE_DELETE
		});
		this.closeScheduleMaintenanceForm();
	}

	/**
	 * This action is used to close any active/open modals and then trigger the iframe close event
	 * @param {*} shouldIFrameConnectionOpen is Boolean, used to hide or show the status maintenance details page
	 */
	@action
	closeScheduleMaintenanceForm(shouldIFrameConnectionOpen) {
		this.isScheduleMaintenanceCreateModalOpen = false;
		this.isScheduleMaintenanceDetailsModalOpen = shouldIFrameConnectionOpen;
		this.isAssociateMaintenanceWindowOpen = false;
		this.isScheduleMaintenanceUpdateModalOpen = false;
		this.isSMWithoutMW = false;
		if(!shouldIFrameConnectionOpen) {
			this.iframe.triggerEvent(IFRAME_EVENTS.CLOSE);
		}
	}

	/**
	 * This action is used to open the schedule maintenance form after creating update
	 */
	@action
	onScheduleMaintenanceUpdateFormCreated() {
		this.isScheduleMaintenanceUpdateModalOpen = false;
		this.isScheduleMaintenanceDetailsModalOpen = true;
	}

	/**
	 * This action handles the closing of the update form
	 */
	@action
	closeScheduleMaintenanceUpdateForm() {
		this.isScheduleMaintenanceUpdateModalOpen = false;
		if(this.isBackButtonShown) {
			this.isScheduleMaintenanceDetailsModalOpen = true;
			this.isBackButtonShown = false;
		}
		else {
			this.iframe.triggerEvent(IFRAME_EVENTS.CLOSE);
		}
	}

	/**
	 * setStatusMaintenance function will statusMaintenanceRecord is there or not
	 * Else will create new record
	 */
	async setStatusMaintenance(id) {
		let statusMaintenanceRecord = this.store.peekRecord('status-maintenance', id);
		if(!statusMaintenanceRecord) {
			statusMaintenanceRecord = await this.store.findRecord('status-maintenance', id, {
				adapterOptions: {
					page_id: this.statusPage.id,
					channel_id: this.model.id,
					channel_name: 'changes'
				}
			});
		}
		this.statusMaintenance = statusMaintenanceRecord;
	}

	/**
	 * This action will be called from the legacy page
	 * and it will handle both the iframe open and update events
	 */
	@action
	async handleIFrameEvents(eventData) {
		const { channelType, eventType, id, maintenanceWindowId, workspaceId} = eventData;

		//Fetching custom field labels
		await this.moduleFieldsService.fetchModuleFields.perform('change', null, workspaceId)
		this.customLabelsFields();
		if(eventType === IFRAME_EVENTS.OPEN) {
      // fetch maintenance window record
      let maintenanceWindowRecord;
      if(maintenanceWindowId) {
        maintenanceWindowRecord = this.store.peekRecord('maintenance-window', maintenanceWindowId);
		if(!(maintenanceWindowRecord && maintenanceWindowRecord.workspaceId)) {
          maintenanceWindowRecord = await this.store.findRecord('maintenance-window', maintenanceWindowId);
        }
      } else {
				maintenanceWindowRecord = this.store.createRecord('maintenance-window');
				if(channelType === CHANNEL_TYPES.SCHEDULE_MAINTENANCE_CREATE) {
					//when trying to publish maintenance without maintenance window
					this.isSMWithoutMW = true;
				}
      }
      this.maintenanceWindow = maintenanceWindowRecord;

			if(channelType === CHANNEL_TYPES.SCHEDULE_MAINTENANCE_CREATE) {
				this.statusMaintenance = this.store.createRecord('status-maintenance', {
					maintenanceWindow: this.maintenanceWindow
				});
				this.isScheduleMaintenanceCreateModalOpen = true;
			} else if(channelType === CHANNEL_TYPES.SCHEDULE_MAINTENANCE_DETAILS) {
				await this.statusPage?.components;
				await this.setStatusMaintenance(id);
				this.isScheduleMaintenanceDetailsModalOpen = true;
			} else if(channelType === CHANNEL_TYPES.SCHEDULE_MAINTENANCE_POST_UPDATES) {
				await this.setStatusMaintenance(id);
				this.statusMaintenanceUpdate =  this.store.createRecord('status-update', {
					postedOn: moment().startOf('minute').toDate(),
				});
				this.isScheduleMaintenanceUpdateModalOpen = true;
			} else if (channelType === CHANNEL_TYPES.ASSOCIATE_MAINTENANCE_WINDOW) {
				this.isAssociateMaintenanceWindowOpen = true;
			}
		}
	}

	/**
	 * @param {boolean} isReload
	 * @description this action is used to the set the reload data
	 */
	@action
	setReloadData(isReload) {
		this.reloadData = isReload;
	}

	/**
	 * This action is used to open the `maintenance update` modal
	 */
	@action
	showUpdateForm(shouldShowBackButton) {
		this.isBackButtonShown = shouldShowBackButton;
		this.statusMaintenanceUpdate =  this.store.createRecord('status-update', {
			postedOn: moment().startOf('minute').toDate(),
		});
		this.isScheduleMaintenanceDetailsModalOpen = false;
		this.isScheduleMaintenanceUpdateModalOpen = true;
	}

	@action
	beforeUnloadListener() {
		this.destroyRTS();
	}

	@action
	destroyRTS(shouldCloseSocket = true) {
		try {
			this.changeDetailsRts.closeRTSConnection(shouldCloseSocket);
			window.removeEventListener('beforeunload', this.beforeUnloadListener);
		} catch(error) {
			/* eslint-disable no-console */
			console.error("Destroy RTS ERROR:", error.message);
		}
	}

	/**
	 * Used to destroy any registered iframe events
	 */
	willDestroy() {
		super.willDestroy(...arguments);
		this.iframe.destroyIframeEvents();
		this.destroyRTS();
	}
}

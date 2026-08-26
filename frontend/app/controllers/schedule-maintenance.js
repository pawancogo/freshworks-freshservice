import Controller from '@ember/controller';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { IFRAME_EVENTS, IFRAME_CHANNEL_LIST } from 'freshservice/constants/iframe';
import {
	CHANNEL_TYPES,
	STATUS_MAINTENANCE_STATUS_CLASS_MAP,
	STATUS_MAINTENANCE_STATUS_MAP,
	STATUS_MAINTENANCE_STATUS,
} from 'freshservice/constants/admin/status-page/maintenance';
import translatePaths from 'freshservice/utils/translate-path-value';
import { DEFAULT_LABEL_FOR_READABLE_FIELDS } from '../constants/changes/module-config';
import TimeUtil from 'freshservice/utils/time-util';
import moment from 'moment';
export default class ScheduleMaintenanceController extends Controller {
	@service iframe;
	@service store;
	@service agentsGroups;
	@service currentAccount;
	@service intl;
	@service router;
	@service moment;
	@service dateTimeFormats;
	@service('sockets.legacy-maintenance-rts') legacyMaintenanceRts;
	@service('module-fields') moduleFieldsService;

	@tracked isScheduleMaintenanceCreateModalOpen = false;
	@tracked isScheduleMaintenanceDetailsModalOpen = false;
	@tracked isScheduleMaintenanceUpdateModalOpen = false;
	@tracked isDisruptionListOpen = false;
	@tracked isStatusPagesListOpen = false;
	@tracked disruptionListMode = 'details';
	@tracked selectedStatusPage = null;
	@tracked loadedStatusMaintenances = [];
	@tracked loadedStatusPages = [];
	@tracked statusMaintenance;
	@tracked statusMaintenanceUpdate;
	@tracked reloadData = false;
	@tracked isBackButtonShown = false;
	@tracked defaultFieldsWithCustomLabel;
	@tracked createdBy;
	@tracked _routeStatusPage = null;

	constructor() {
		super(...arguments);
		this.iframe.registerIframeEvent(IFRAME_CHANNEL_LIST.SCHEDULE_MAINTENANCE, {
			[IFRAME_EVENTS.OPEN]: this.handleIFrameEvents,
			[IFRAME_EVENTS.UPDATED]: this.handleIFrameEvents
		});
		this.router.on('routeDidChange', this, this.onRouteChange);
		this.initRTS();
	}

	/**
	 * Setting custom field labels
	 */

	customLabelsFields() {
		const translatedDefaultValues = translatePaths(DEFAULT_LABEL_FOR_READABLE_FIELDS, this.intl);
		const customLabels = {};
		for (const [key, value] of Object.entries(translatedDefaultValues)) {
			const resultLabel = this.moduleFieldsService.changeFormFieldHash?.[key]?.label || value;
			customLabels[key] = resultLabel;
		}
		this.defaultFieldsWithCustomLabel = customLabels;
	}
	
	initRTS() {
		this.legacyMaintenanceRts.initializeRTSConnection({ reuseInstanceIfExisting: true });
		window.addEventListener('beforeunload', this.beforeUnloadListener);
	}

	@action
	onRouteChange() {
		this.iframe.triggerEvent(IFRAME_EVENTS.COMPONENT_LOADED);
	}

	@action
	async onScheduleMaintenanceSubmit(shouldIFrameConnectionOpen) {
		const agent = this.agentsGroups.agents?.find(
			(agent) => parseInt(agent.id) === this.statusMaintenance.userId
		);
		this.createdBy = agent ? agent : {
			forgottenUser: true,
			displayName: this.intl.t('collab_widget.email.forgotten_user_text')
		};
		const statusMaintenance = {
			statusMaintenanceId: this.statusMaintenance.id,
			statusMaintenanceDisplayId: this.statusMaintenance.humanDisplayId,
			statusMaintenanceTitle: this.statusMaintenance.title,
			statusMaintenanceCreatedOn: this.statusMaintenance.createdAt,
			statusMaintenanceUpdatedOn: this.statusMaintenance.updatedAt,
			statusMaintenanceStatus: this.intl.t(
				STATUS_MAINTENANCE_STATUS_MAP[this.statusMaintenance.status]
			),
			statusMaintenanceStatusClass:
				STATUS_MAINTENANCE_STATUS_CLASS_MAP[this.statusMaintenance.status],
			statusMaintenanceUserName: this.createdBy.displayName,
			statusMaintenanceUserEmail: this.createdBy.email,
		};
		this.iframe.triggerEvent(IFRAME_EVENTS.UPDATED, {
			channelType: CHANNEL_TYPES.SCHEDULE_MAINTENANCE_CREATE,
			statusMaintenance
		});
		await this.loadStatusMaintenances.perform();
		this.closeScheduleMaintenanceForm(shouldIFrameConnectionOpen);
	}

	@action
	async onScheduledMaintenanceDeleted() {
		await this.loadStatusMaintenances.perform();

		this.iframe.triggerEvent(IFRAME_EVENTS.UPDATED, {
			channelType: CHANNEL_TYPES.SCHEDULE_MAINTENANCE_DELETE
		});
		this.isScheduleMaintenanceDetailsModalOpen = false;
		if (!this.isDisruptionListOpen || this.loadedStatusMaintenances.length === 0) {
			this.iframe.triggerEvent(IFRAME_EVENTS.CLOSE);
		}
	}

	@action
	async closeScheduleMaintenanceForm(shouldIFrameConnectionOpen) {
		this.isScheduleMaintenanceCreateModalOpen = false;
		this.isScheduleMaintenanceDetailsModalOpen =
			this.isDisruptionListOpen || this.isStatusPagesListOpen
				? false
				: shouldIFrameConnectionOpen;
		this.isScheduleMaintenanceUpdateModalOpen = false;
		this.selectedStatusPage = null;
		if (this.statusPagesWithoutMaintenance.length === 0) {
			this.isStatusPagesListOpen = false;
			this.iframe.triggerEvent(IFRAME_EVENTS.CLOSE);
		}
		if (!shouldIFrameConnectionOpen && !this.isStatusPagesListOpen && !this.isDisruptionListOpen) {
			this.iframe.triggerEvent(IFRAME_EVENTS.CLOSE);
		}
	}

	@action
	onScheduleMaintenanceUpdateFormCreated() {
		this.isScheduleMaintenanceUpdateModalOpen = false;
		this.isScheduleMaintenanceDetailsModalOpen = true;
	}

	@action
	closeScheduleMaintenanceUpdateForm() {
		this.isScheduleMaintenanceUpdateModalOpen = false;
		if (this.isBackButtonShown) {
			this.isScheduleMaintenanceDetailsModalOpen = true;
			this.isBackButtonShown = false;
		}
		if (!this.isDisruptionListOpen) {
			this.iframe.triggerEvent(IFRAME_EVENTS.CLOSE);
		}
	}

	@action
	async handleIFrameEvents(eventData) {
		const { channelType, eventType, id, workspaceId, currentStatusPageId } = eventData;

		//Fetching custom field labels
		await Promise.all([
			this.moduleFieldsService.fetchModuleFields.perform(
				'change',
				null,
				workspaceId
			),
			this.loadStatusPages.perform()
		]);
		this.customLabelsFields();
		if (eventType === IFRAME_EVENTS.OPEN) {
			if (channelType === CHANNEL_TYPES.SCHEDULE_MAINTENANCE_CREATE) {
				this.statusMaintenance = this.store.createRecord('status-maintenance', {
					maintenanceWindow: this.model,
				});
				this.isScheduleMaintenanceCreateModalOpen = true;
			} else if (channelType === CHANNEL_TYPES.SCHEDULE_MAINTENANCE_DETAILS) {
				await this.setStatusMaintenance(id, currentStatusPageId);
				await this.statusPage?.components;
				this.isScheduleMaintenanceDetailsModalOpen = true;
			} else if (
				channelType === CHANNEL_TYPES.SCHEDULE_MAINTENANCE_POST_UPDATES
			) {
				await this.setStatusMaintenance(id, currentStatusPageId);
				this.statusMaintenanceUpdate = this.store.createRecord(
					'status-update',
					{
						postedOn: moment().startOf('minute').toDate(),
					}
				);
				this.isScheduleMaintenanceUpdateModalOpen = true;
			} else if (channelType === CHANNEL_TYPES.SCHEDULE_MAINTENANCE_LIST) {
				this.disruptionListMode = eventData.listMode || 'details';
				await this.loadStatusMaintenances.perform();
				this.isDisruptionListOpen = true;
			} else if (channelType === CHANNEL_TYPES.STATUS_PAGES_LIST) {
				await this.loadStatusMaintenances.perform();
				this.isStatusPagesListOpen = true;
			}
		}
	}

	/**
	 * setStatusMaintenance function will statusMaintenanceRecord is there or not
	 * Else will create new record
	 */
	async setStatusMaintenance(id, currentStatusPageId) {
		let maintenanceId = `${currentStatusPageId}:${id}`;
		let statusPageId = currentStatusPageId;
		let statusMaintenanceRecord = this.store.peekRecord(
			'status-maintenance',
			maintenanceId
		);
		if (!statusMaintenanceRecord) {
			statusMaintenanceRecord = await this.store.findRecord(
				'status-maintenance',
				id,
				{
					adapterOptions: {
						page_id: statusPageId,
						channel_id: this.model.id,
						channel_name: 'maintenance-windows',
					},
				}
			);
			
		}
		this.statusMaintenance = statusMaintenanceRecord;
	}

	@action
	setReloadData(isReload) {
		this.reloadData = isReload;
	}

	@action
	showUpdateForm(shouldShowBackButton) {
		this.isBackButtonShown = shouldShowBackButton;
		this.statusMaintenanceUpdate = this.store.createRecord('status-update', {
			postedOn: moment().startOf('minute').toDate(),
		});
		this.isScheduleMaintenanceDetailsModalOpen = false;
		this.isScheduleMaintenanceUpdateModalOpen = true;
	}

	get statusPage() {
		if (!this.loadedStatusPages?.length) {
			return null;
		}
	
		const targetId = this.statusMaintenance?.statusPageId;
	
		if (!targetId) {
			return this._routeStatusPage;
		}
	
		return this.loadedStatusPages.findBy('id', String(targetId));
	}

	set statusPage(statusPage) {
		this._routeStatusPage = statusPage;
	}

	get disruptions() {
		return this.loadedStatusMaintenances.map((maintenance) => {
			return {
				item: maintenance,
				humanDisplayId: maintenance.humanDisplayId,
				title: maintenance.statusPage?.get('name') || '',
				name: maintenance.title,
				dateInfo: this.getMaintenanceDateInfo(maintenance),
				statusDetails: maintenance.statusDetails || {
					statusClass: '',
					labelKey: '',
				},
			};
		});
	}

	getMaintenanceDateInfo(maintenance) {
		const isPublished = this.moment
			.moment(maintenance.createdAt)
			.isSame(this.moment.moment(maintenance.updatedAt));
		const publishedText = isPublished
			? this.intl.t('fs.common.published_on')
			: this.intl.t('fs.common.updated_on');
		const dateText = TimeUtil.formatDate(
			maintenance.updatedAt,
			this.dateTimeFormats.getFormat['dateTimeAtWithoutDayFormatted'],
			this.moment
		);
		return `${publishedText} ${dateText}`;
	}

	get statusPagesWithoutMaintenance() {
		const statusPageIdsWithMaintenance = this.loadedStatusMaintenances.map(
			(m) => m.statusPageId
		);
		return this.loadedStatusPages.filter(
			(sp) => !statusPageIdsWithMaintenance.includes(String(sp.id))
		);
	}

	@(task(function* () {
		try {
			let adapterOptions = {
				channel_id: this.model.id,
				channel_name: 'maintenance-windows',
				maintenance_window_id: this.model.id
			};

			const maintenances = yield this.store.query('status-maintenance', {
				adapterOptions,
			});

			this.loadedStatusMaintenances = maintenances;
		} catch (error) {
			console.error('Error loading status maintenances:', error);
			this.loadedStatusMaintenances = [];
		}
	}).drop())
	loadStatusMaintenances;

	@(task(function* () {
		try {
			const statusPages = yield this.store.findAll('status-page', {
				adapterOptions: { workspaceId: this.model.workspaceId },
			});
			this.loadedStatusPages = statusPages;
		} catch (error) {
			console.error('Error loading status pages:', error);
			this.loadedStatusPages = [];
		}
	}).drop())
	loadStatusPages;

	get isLimitReached() {
		return (
			this.loadedStatusMaintenances.length >= this.loadedStatusPages.length
		);
	}

	get widgetConfig() {
		const maintenancesNotCompleted = this.loadedStatusMaintenances.filter(
			(m) => m.status !== STATUS_MAINTENANCE_STATUS.COMPLETED
		);
		return {
			isLimitReached: this.isLimitReached,
			hasUpsertPermission: true,
			hasDisruptionsToUpdate: maintenancesNotCompleted.length > 0,
		};
	}

	@action
	closeDisruptionsList() {
		this.isDisruptionListOpen = false;
		this.disruptionListMode = 'details';
		this.iframe.triggerEvent(IFRAME_EVENTS.CLOSE);
	}

	@action
	handleDisruptionSelect(selectedMaintenance) {
		try {
			this.statusMaintenance = selectedMaintenance;

			if (this.disruptionListMode === 'details') {
				this.isScheduleMaintenanceDetailsModalOpen = true;
			} else {
				this.statusMaintenanceUpdate = this.store.createRecord(
					'status-update',
					{
						postedOn: moment().startOf('minute').toDate(),
					}
				);
				this.isScheduleMaintenanceUpdateModalOpen = true;
			}
		} catch (error) {
			console.error('Error handling disruption select:', error);
		}
	}

	@action
	closeStatusPagesModal() {
		this.isStatusPagesListOpen = false;
		this.iframe.triggerEvent(IFRAME_EVENTS.CLOSE);
	}

	@action
	showStatusPagesListFromModal() {
		this.isStatusPagesListOpen = true;
	}

	@action
	async showMaintenanceFormForStatusPage(statusPage) {
		this.selectedStatusPage = statusPage;

		const newMaintenance = this.store.createRecord('status-maintenance', {
			maintenanceWindow: this.model,
			statusPage: statusPage,
		});
		this.statusMaintenance = newMaintenance;

		this.isScheduleMaintenanceCreateModalOpen = true;
	}

	@action
	beforeUnloadListener() {
		this.destroyRTS();
	}

	@action
	destroyRTS(shouldCloseSocket = true) {
		try {
			this.legacyMaintenanceRts.closeRTSConnection(shouldCloseSocket);
			window.removeEventListener('beforeunload', this.beforeUnloadListener);
		} catch (error) {
			/* eslint-disable no-console */
			console.error('Destroy RTS ERROR:', error.message);
		}
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.iframe.destroyIframeEvents();
		this.destroyRTS();
	}
}

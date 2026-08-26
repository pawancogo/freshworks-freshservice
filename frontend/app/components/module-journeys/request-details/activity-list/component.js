import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { A } from '@ember/array';
import { task, timeout } from 'ember-concurrency';
import { reads } from "macro-decorators";
import { inject as service } from '@ember/service';
import { ACTIVITY_FILTER_CONFIG, SELECT_ALL_PHASE, JOURNEY_ENTITY_STATUS_MAP as STATUS_MAP, ACTIVITY_TYPE_MAP } from 'freshservice/constants/module-journeys';
import FieldUtils from 'freshservice/utils/field-utils';
import { jsonStringify, getEnvValue } from 'freshservice/utils/common';
import { run } from '@ember/runloop';

const EDITABLE_JOURNEY_REQUEST_STATES = [
	STATUS_MAP.in_progress,
	STATUS_MAP.completed
];

const DEFAULT_PER_PAGE = 10;
const TABLE_PAGINATION_PER_PAGE =  [10, 20, 30, 40, 50];
const TABLE_COLUMNS = [
	'select',
	'activity',
	'type',
	'phase',
	'assignee',
	'status',
	'state',
	'created_at',
	'due_date'
];
const PHASE_QUERY_HASH = {
	'value': '',
	'condition': 'journey_request_phase_id',
	'operator': 'is',
	'type': 'default'
};

const POLLING_INTERVAL = getEnvValue({ prod: 1000, test: 100 });
const MAX_RETRIES = getEnvValue({ prod: 5, test: 1 });
export default class ActivityListComponent extends Component {
	@service intl;
	@service flashMessages;
	@service store;
	@service fetch;
	@service moduleFields;
  @service currentUser;
	@service router;
	@service moment;
	@service exceptionHandler;
	@service('journey-request') journeyRequestService;
	@service('sockets.journey-request-details-rts') requestRtsInstance;
	@service logger;
	@tracked showFilter;
	@tracked isFilterApplied;
	@tracked selectedActivities;
	@reads('args.journeyRequestId') journeyRequestId;
	@reads('args.journeyRequest') journeyRequest;
	@reads('args.selectedPhase') selectedPhase;
	@tracked activityList;
	@tracked showActivityDetailsModal;
	@tracked activityIdForDetailsModal;

	@tracked meta;
	@tracked page;
	@tracked perPageRecords;
	@tracked filterQueryHashPayload;
	@tracked filterQueryHashModel;
	@tracked activityFormFields;
	@tracked isAllActivitiesSelected;
	@tracked pollingTries = 0;
	@tracked activitiesLoaded = false;

	get hasEditPrivilege() {
    return this.journeyRequestService.canEditRequest;
  }

	/**
	 * Checks if the bulk actions are enabled for the journey request
	 * Bulk actions are enabled for the journey request in the following states:
	 * - In Progress
	 * - Completed
	 */
	get areBulkActionsEnabled() {
    return this.journeyRequest && EDITABLE_JOURNEY_REQUEST_STATES.includes(this.journeyRequest.status);
  }

	/**
	 * Used to show the placeholder when the journey request is in the initiated state
	 */
	get isRequestInInitiatedState() {
		return this.journeyRequest && this.journeyRequest.status === STATUS_MAP.initiated;
	}

	get isRequestInProgressState() {
		return this.journeyRequest && this.journeyRequest.status === STATUS_MAP.in_progress;
	}

	/**
	 * Checks if the bulk actions can be viewed for the journey request
	 * Bulk actions can be viewed if there are activities to select and the bulk actions are enabled
	 * and the user has the edit privilege
	 */
	get canPerformBulkActions() {
		return this.hasEditPrivilege && this.activityList?.length > 0 && this.areBulkActionsEnabled;
	}

	get totalRecords() {
		return this.meta?.count || 0;
	}

	get tablePerPageCounts() {
		return TABLE_PAGINATION_PER_PAGE;
	}

	get tableColumns() {
		if (this.canPerformBulkActions) {
			return TABLE_COLUMNS;
		}
		return TABLE_COLUMNS.filter(column => column !== 'select');
	}

	get hasActivities() {
		return this.activityList?.length > 0;
	}

	get noActivitiesFilterSubText() {
		const line1 = this.intl.t('fs.journeys.journey_requests.filters.no_filtered_entity_line2');
		const line2 = this.intl.t('fs.journeys.journey_requests.filters.no_filtered_entity_line3');
		return this.selectedPhase?.id ? `${line1}${line2}` : `${line1}`;
	}

	get requestStatusUpdates() {
    return this.requestRtsInstance.requestStatusUpdates;
  }
  
  get recentRequestStatusUpdate() {
    return this.requestStatusUpdates[this.requestStatusUpdates.length - 1];
  }

	get activityStatusUpdates() {
		return this.requestRtsInstance.activityUpdates;
	}

	get recentActivityStatusUpdate() {
		return this.activityStatusUpdates[this.activityStatusUpdates.length - 1];
	}

	/**
	 * Once a journey request is created, the activities are indexed and then seeded in the background
	 * So before they are seeded, the activity list is empty if fetched immediately after the request is created
	 */
	get noSeededActivities() {
		return this.isRequestInProgressState && !this.isFilterApplied && this.activityList?.length === 0;
	}

	constructor() {
		super(...arguments);
		this.initializePage();
		this.getModuleFields();
	}

	async getModuleFields() {
		await this.moduleFields.fetchModuleFields.perform(ACTIVITY_FILTER_CONFIG.module, null, null);
		this.activityFormFields = this.moduleFields[`${ACTIVITY_FILTER_CONFIG.module}FormFields`];
	}

	resetActivityListAndLoad() {
		this.selectedActivities = A([]);
		this.fetchActivityList.perform();
	}

	async fetchAndUpdateActivity(displayId) {
		try {
			const response = await this.fetch.request(`journeys/requests/${this.journeyRequestId}/activities/${displayId}`, '', '', 'journey');
			const activityJson = response.journey_request_activity;
			this.logger.info('[RTS] activity latest status', activityJson.status);
			this.store.pushPayload({
				'journey-request-activity': activityJson,
				'user': response.users
			});
		} catch(err) {
			this.logger.error('[RTS] error fetching and updating activity', err);
			this.journeyRequestService.redirectToDashboardIfFeatureIsRemoved.perform(err);
		}
	}

	@action
	refreshAndUpdateActivities() {
		run.next(() => {
			if (this.requestRtsInstance.reloadSpecificActivities) {
				const differentActorActivityUpdates = this.activityStatusUpdates.filter(update => update.isDifferentActor);
				this.requestRtsInstance.reloadSpecificActivities = false; // Reset the reload specific activities flag
				this.requestRtsInstance.activityUpdates = []; // Reset the activity updates
				differentActorActivityUpdates.forEach((update) => { 
					const displayId = update.model_properties.display_id;
					this.fetchAndUpdateActivity(displayId);
				});
			}
		})
	}

	/**
	 * RTS use-case
	 * 
	 * @returns
	 */
	@action
	onActivityStatusUpdate() {
		if (!this.recentActivityStatusUpdate) {
			return;
		}
		run.next(async () => {
			if (this.recentActivityStatusUpdate && !this.recentActivityStatusUpdate?.isDifferentActor && !this.recentActivityStatusUpdate?.activitiesUpdated) {
				const displayId = this.recentActivityStatusUpdate.model_properties.display_id;
				const activity = this.activityList.findBy('displayId', displayId);
				// if activity is present in view, then update the activity details
				if (activity) {
					// if the activity is cancelled or failed, then update the activity details via API call
					if ([STATUS_MAP.skipped, STATUS_MAP.failed].includes(this.recentActivityStatusUpdate.toStatus)) {
						this.fetchAndUpdateActivity(displayId);
					} else {
						// Since we are updating the activity model attribute directly via RTS , the below approach ensure the record is not in
						// dirty/changed state in the store. Which could get reverted if a rollback happens
						this.store.push({
							data: {
								id: `${activity.id}`,
								type: 'journey-request-activity',	
								attributes: {
									status: this.recentActivityStatusUpdate.toStatus
								}
							}
						});
					}
				}
				this.recentActivityStatusUpdate.activitiesUpdated = true;
			}
		});
	}

	/**
	 * RTS use-case: Callback when the request status is updated via RTS
	 * 
	 * @returns
	 */
	@action
	async onRequestStatusUpdate() {
		if (!this.recentRequestStatusUpdate && !this.requestRtsInstance.reloadActivities) {
			if (this.activitiesLoaded) {
				this.pollAndRefreshActivities();
			}
			return;
		}
		if (this.recentRequestStatusUpdate && !this.recentRequestStatusUpdate?.isDifferentActor && !this.recentRequestStatusUpdate?.activitiesUpdated) {
			this.silentlyUpdateActivities();
		} else {
			this.initializePage({ retainPerPage : true}); // Reset the page and activity list
			this.requestRtsInstance.setEntityReloadState(null, false);
		}
	}

	/**
	 * RTS use-case: We silently update the activities when the request status
	 *  is updated by the same actor 
	 * @returns
	 */
	async silentlyUpdateActivities() {
		this.recentRequestStatusUpdate.activitiesUpdated = true;
		this.page = 1;
		this.resetSelection();
		const response = await this._fetchActivityList();
		this._formatResponse(response);
		// Poll for the activities when the status switches to IN_PROGRESS from INITIATED and activities have not been indexed and loaded yet
		this.pollAndRefreshActivities();
	}

	@action
	pollAndRefreshActivities() {
		if (this.noSeededActivities) {
			this.pollForActivitiesTask.perform();
		}
	}

	/**
	 * RTS use-case
	 * 
	 * @returns
	 */
	@(task(function*(timer = POLLING_INTERVAL) {
		this.pollingTries += 1;
		yield timeout(timer);
		const response = yield this._fetchActivityList();
		this._formatResponse(response);
		if (this.activityList.length === 0 && this.pollingTries < MAX_RETRIES) {
			this.pollForActivitiesTask.perform(timer * 1.5);
		} else {
			this.pollForActivitiesTask.cancelAll();
		}
	}).keepLatest()) pollForActivitiesTask;

	/**
	 * Checks if the activity can be reassigned
	 * Activities that can be reassigned are:
	 * - Form
	 * - Task
	 * @param {Object} activity 
	 * @returns {Boolean}
	 */
	@action
	allowReassignment(activity) {
		return (activity.type === ACTIVITY_TYPE_MAP.form || activity.type === ACTIVITY_TYPE_MAP.task);
	}

	/**
	 * This method is used to reset the selection of the activities
	 * Used on bulk actions
	 */
	@action
	resetSelection() {
		this.selectedActivities = A([]);
		this.isAllActivitiesSelected = false;
		this.activityList.forEach((activity) => {
			activity.isSelected = false;
		});
	}

	/**
	 * This method is used to initialize the page variables
	 */
	@action
	initializePage(options = {}) {
		this.isAllActivitiesSelected = false;
		this.page = 1;
		this.perPageRecords = options.retainPerPage ? this.perPageRecords : DEFAULT_PER_PAGE;
		this.showFilter = false;
		this.activityList = A([]);
		this.resetActivityListAndLoad();
	}

	@action
	onPageChange(page) {
		this.page = page;
		this.resetActivityListAndLoad();
	}

	@action 
	onPerPageChange(perPageRecords) {
		this.page = 1; // Reset the page to 1 when the per page records are changed
		this.perPageRecords = perPageRecords;			
		this.resetActivityListAndLoad();
	}

	/**
	 * This method is used to update the list of selected activities
	 * @param {Object} selectedActivityInfo 
	 */
	updatedSelectedActivities({ activity, checked }) {
		if (!checked) {
			this.selectedActivities = A(this.selectedActivities.filter(activityItem => activityItem.id != activity.id));
		} else {
			if(!this.selectedActivities.findBy('id', activity.id)) {
				this.selectedActivities.pushObject(activity);
			}
		}
	}

	@action
	onSelectAll() {
		this.isAllActivitiesSelected = !this.isAllActivitiesSelected;
		if (this.isAllActivitiesSelected) {
			this.activityList.forEach((activity) => {
				activity.isSelected = true;
				this.updatedSelectedActivities({ activity, checked: true });
			});
		} else {
			this.activityList.forEach((activity) => {
				activity.isSelected = false;
			});
			// Clear the selected activities
			this.selectedActivities = A([]);
		}
	}

	/**
	 * This method is callback for the individual row selection
	 * @param {String} id 
	 * @param {Number} activityId 
	 */
	@action
	onChange(id, activity) {
		activity.isSelected = !activity.isSelected;
		this.updatedSelectedActivities({ activity, checked: activity.isSelected });
		this.isAllActivitiesSelected = this.activityList.every(activity => activity.isSelected);
	}

	@action
	toggleFilterModal() {
		this.showFilter = !this.showFilter;
	}

	@action
	clearFilter() {
		this.filterQueryHashPayload = [];
		this.filterQueryHashModel = [];
		this.isFilterApplied = false;
		this.page = 1;
		this.resetActivityListAndLoad();
	}

	/**
	 * When there are no filter results, we need to show the activities across all phases
	 */
	@action
	acrossAllPhases() {
		this.args.setSelectedPhase(SELECT_ALL_PHASE);
	}

	@action
	applyFilter(filterQueryHashPayload) {
		this.page = 1;
		if (filterQueryHashPayload?.length > 0) {
			this.showFilter = false; // Close the filter modal
			this.isFilterApplied = true; // Show a red dot on the filter icon to indicate that the filter is applied
		} else {
			this.isFilterApplied = false;
		}
		this.filterQueryHashModel = JSON.parse(jsonStringify(filterQueryHashPayload));
		this.filterQueryHashPayload = FieldUtils.processQueryHashForAPI(jsonStringify(filterQueryHashPayload), this.moment, ['due_date'], false, 'journey-request-activity', true);
		this.resetActivityListAndLoad();
	}

	/**
	 * This is a helper method that returns the promise for the activity list
	 * @returns {Promise}
	 */
	async _fetchActivityList() {
		const queryPayload = {
			journeyRequestId: this.journeyRequestId,
			phaseId: this.selectedPhase?.id,
			page: this.page,
			per_page: this.perPageRecords,
		};

		if (this.isFilterApplied) {
			// If the filter is applied, we need to add the phase query hash to the query payload
			const phaseQueryHash = this.selectedPhase?.id ? { ...PHASE_QUERY_HASH, value: this.selectedPhase?.id } : null;
			const queryHash = phaseQueryHash ? [phaseQueryHash, ...this.filterQueryHashPayload] : this.filterQueryHashPayload;
			queryPayload.query_hash = queryHash;
		}

		return this.store.query('journey-request-activity', queryPayload);
	}

	/**
	 * This method is used to format the response from the API call
	 * It sets the meta and activity list
	 * @param {Object} response 
	 */
	_formatResponse(response) {
		this.meta = response.meta;
		this.activityList = response.toArray(); 
		this.activityList.forEach((activity) => {
			activity.isSelected = false;
		});
	}

	/**
	 * This methods loads the activity list for the selected phase
	 * This is the primary method that is called when the component is initialized
	 * and when the page is changed/filter is applied
	 */
	@(task(function* () {
		try {
			const response = yield this._fetchActivityList();
			this._formatResponse(response);
			this.activitiesLoaded = true; // This sets the flag that the activities have been loaded for the first time
			window.scrollTo(0, 0);
			this.pollAndRefreshActivities();
		} catch(err) {
			// For the case of 401, 403, 404, we don't want to show the flash message
			if (err.suppressErrorFlash) {
				this.logger.error('[Error] Activity list fetch failed', err);
				this.journeyRequestService.redirectToDashboardIfFeatureIsRemoved.perform(err, true);
				return;
			}
			this.exceptionHandler.handleException(err);
		}
	}).drop()) fetchActivityList;

	@action
	openActivityDetailsModal(activityId) {
		this.activityIdForDetailsModal = activityId;
		this.showActivityDetailsModal = true;
	}

	@action
	closeActivityDetailsModal() {
		this.showActivityDetailsModal = false;
		this.activityIdForDetailsModal = null;
	}
}

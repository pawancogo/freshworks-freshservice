import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { reads } from "macro-decorators";
import { A } from '@ember/array';
import { SELECT_ALL_PHASE, JOURNEY_ENTITY_STATUS_MAP } from 'freshservice/constants/module-journeys';
import { run } from '@ember/runloop';

export default class PhasesListComponent extends Component {
	@service intl;
	@service flashMessages;
	@service store;
	@service fetch;
	@service exceptionHandler;
	@service('journey-request') journeyRequestService;

	@tracked showTicketDetails;
	@tracked phasesList;
	@reads('args.journeyRequestId') journeyRequestId;
  @reads('args.journeyRequest') journeyRequest;
	@reads('args.selectedPhase') selectedPhase;
  @service('sockets.journey-request-details-rts') requestRtsInstance;
	@service logger;
	constructor() {
		super(...arguments);
		this.initializePage();
		// Based on the journey request id and selected phase, fetch the phases list
		this.fetchPhasesList.perform();
	}

	get requestStatusUpdates() {
    return this.requestRtsInstance.requestStatusUpdates;
  }
  
  get recentRequestStatusUpdate() {
    return this.requestStatusUpdates[this.requestStatusUpdates.length - 1];
  }

	get isRequestInInitiatedState() {
		return this.journeyRequest && this.journeyRequest.status === JOURNEY_ENTITY_STATUS_MAP.initiated;
	}

	get showLoadingShimmer() {
		return this.fetchPhasesList.isRunning || (this.isRequestInInitiatedState && !this.hasPhases);
	}

	get selectedPhase() {
		return this.args.selectedPhase || SELECT_ALL_PHASE;
	}

	get hasPhases() {
		return this.phasesList?.length > 0;
	}

	/**
	 * This method is used to initialize the page variables
	 */
	initializePage() {
		this.phasesList = A([]);
		this.showTicketDetails = true;
	}

	// call the parent component callback to pass the selected phase
	@action
	onPhaseSelect(phase) {
		this.args.setSelectedPhase(phase || SELECT_ALL_PHASE);
	}

	/**
	 * This is a callback when the journey request status is updated via RTS callback
	 */
	@action
	onRequestStatusUpdate() {
		if (!this.recentRequestStatusUpdate && !this.requestRtsInstance.reloadPhases) {
			return;
		}
		// If the recent request status update is by the same actor and the phases are not not updated via different actor, then update the phases silently
		if (this.recentRequestStatusUpdate && !this.recentRequestStatusUpdate?.isDifferentActor && !this.recentRequestStatusUpdate?.phasesUpdated) {
			this.silentlyUpdatePhases.perform();
		} else { // If the recent request status update is by different actor or the phases are updated via different actor, then update the phases and show shimmers
			this.refreshPhases();
		}
	}

	/**
	 * Refresh phases when there is a request status update or when the request
	 * is updated via different actor. This is to handle the phases ordering as well
	 */
	@action
	refreshPhases() {
		if (this.requestRtsInstance.reloadPhases) {
			this.initializePage();
			this.fetchPhasesList.perform();
			run.next(() => {
				this.requestRtsInstance.setEntityReloadState(false, null);
			});
		}	
	}

	loadPhasesList() {
	 return this.store.query('journey-request-phase', {
			journeyRequestId: this.journeyRequestId
		});
	}

	/**
	 * Fetch the phases list silently without showing shimmers
	 * Update the phases list so the phases are repositioned
	 * Set the selected phase
	 */
	@(task(function* () {
		const phasesList = yield this.loadPhasesList();
		this.recentRequestStatusUpdate.phasesUpdated = true;
		this.phasesList = phasesList;
	}).drop()) silentlyUpdatePhases;

	/**
	 * This method is used to fetch the list of phases for the journey request
	 * based on journey configuration
	 */
	@(task(function* () {
		try {
			this.phasesList = yield this.loadPhasesList();
		} catch(err) {
			// For the case of 401, 403, 404, we don't want to show the flash message
			if (err.suppressErrorFlash) {	
				this.logger.error('[Error] Phases list fetch failed', err);
				this.journeyRequestService.redirectToDashboardIfFeatureIsRemoved.perform(err, true);
				return;
			}
			this.exceptionHandler.handleException(err);
		}
	}).drop()) fetchPhasesList;
}

import Component from '@glimmer/component';
import { A } from '@ember/array';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { reads } from "macro-decorators";
import { task } from 'ember-concurrency';
import { REQUEST_STATUS_BADGE_MAPPING, JOURNEY_ENTITY_STATUS_MAP as STATUS_MAP } from 'freshservice/constants/module-journeys';
import { MODULE_CONFIG } from 'freshservice/constants/journeys/requests/module-config';  
import { getStickyTopOffset, hookDynamicBannerBasedCalc } from 'freshservice/utils/common'; 
import { getRequestDetailsHeaderOffset } from 'freshservice/utils/modules/journeys/common';  
import { run } from '@ember/runloop';

const TRANSITION_STATUSES = [STATUS_MAP.deletion_in_progress, STATUS_MAP.cancellation_in_progress];
const EDITABLE_STATUSES = [STATUS_MAP.in_progress, STATUS_MAP.cancelled, STATUS_MAP.completed, STATUS_MAP.failed, STATUS_MAP.expired];
const CANCELLABLE_STATUSES = [STATUS_MAP.in_progress, STATUS_MAP.cancellation_in_progress]; // We will show the cancel for transient statuses as well but it will be disabled
const DELETABLE_STATUSES = [STATUS_MAP.initiated, STATUS_MAP.in_progress, STATUS_MAP.completed, STATUS_MAP.cancelled, STATUS_MAP.expired, STATUS_MAP.failed, ...TRANSITION_STATUSES]; // We will show the delete for transient statuses as well but it will be disabled

export default class ModuleJourneysDetailsShowComponent extends Component {
  @service intl;
  @service currentUser;
  @service currentAccount;
  @service fetch;
  @service flashMessages;
  @service store;
	@service router;
  @service exceptionHandler;
  @service('sockets.journey-request-details-rts') requestRtsInstance;
  @service logger;
  @service('journey-request') journeyRequestService;

  @reads("currentUser.isRtl") isRtl;
  @reads('args.journeyRequestId') journeyRequestId;
  @tracked activeTabIndex;
  @tracked tabs;
  @tracked showSidebar;
  @tracked journeyRequest; // Journey request details
  @tracked journeyRequestActionMeta;
  @tracked showConfirmationModal;
  @tracked journeyRequestJsonData;
  @tracked showTitleEditModal;
  @tracked meta;
  @tracked showMoveWorkspaceModal;
  @tracked stickyState;
  @tracked bannerListenerHash = {
    phasesTracked: false,
    journeyMetaInfoTracked: false,
  };
  @tracked requestDetailsHeaderOffset;

  moduleConfig = MODULE_CONFIG;

  get entityModelAsArray() {
		return A([this.journeyRequest]);
	}

  get badgeClass() {
    return `ember-badge-${REQUEST_STATUS_BADGE_MAPPING[this.journeyRequest?.status]}`;
  }

  get toggleSidebarTooltip() {
    const rootKey = "fs.journeys.journey_requests";
    return this.showSidebar ? this.intl.t(`${rootKey}.hide_sidebar`) : this.intl.t(`${rootKey}.show_sidebar`);
  }

  get requestStatus() {
    return this.journeyRequest?.status;
  }

  /*** Privileges Start */
  get hasEditRequestPrivilege() {
    return this.journeyRequestService.canEditRequest;
  }

  get hasDeleteRequestPrivilege() {
    return this.journeyRequestService.canDeleteRequest;
  } 

  get hasCancelRequestPrivilege() {
    return this.journeyRequestService.canCancelRequest;
  }
  /*** Privileges End */

  /*** Edit Request Button Start */ 
  get showEditRequestButton() {
    return this.hasEditRequestPrivilege && EDITABLE_STATUSES.includes(this.requestStatus);
  }

  get showMoveWorkspaceButton() {
    return this.currentAccount.isMultiWorkspaceMode && this.hasEditRequestPrivilege;
  }

  get disableEditRequestButton() {
    return TRANSITION_STATUSES.includes(this.requestStatus);
  }
  /*** Edit Request Button End */

  /*** Cancel Request Button Start */
  get showCancelRequestButton() {
    return this.hasCancelRequestPrivilege && CANCELLABLE_STATUSES.includes(this.requestStatus);
  }

  get disableCancelRequestButton() {
    return TRANSITION_STATUSES.includes(this.requestStatus);
  }
  /*** Cancel Request Button End */

  /*** Delete Request Button Start */
  get showDeleteRequestButton() {
    return this.hasDeleteRequestPrivilege && DELETABLE_STATUSES.includes(this.requestStatus);
  }

  get disableDeleteRequestButton() {
    return TRANSITION_STATUSES.includes(this.requestStatus);
  }

  /*** Delete Request Button End */

  get showQuickActions() {
    return this.showMoveWorkspaceButton || this.hasDeleteRequestPrivilege || this.hasCancelRequestPrivilege;
  }

  get requestStatusUpdates() {
    this.logger.info('[RTS] prop to hold the updates', this.requestRtsInstance.requestStatusUpdates); 
    return this.requestRtsInstance?.requestStatusUpdates || [];
  }

  get recentRequestStatusUpdate() {
    return this.requestStatusUpdates[this.requestStatusUpdates.length - 1];
  }

  get stickyTop() {
    return getStickyTopOffset();
  }

	get breadcrumbs() {
		let items =  [
			{
				title: this.intl.t("fs.modules.Journey-requests"),
				testId: 'request-details-title',
				linkToPjax: {
					transitionTo: {
						name: "journeys.requests.view.index",
					},
				},
			},
		]
		if (this.journeyRequest?.humanDisplayId) {
			items.push({
				title: '#' + this.journeyRequest.humanDisplayId,
				testId: "journey-req-human-display-id"
			})
		}
		return items;
	}

  constructor() {
    super(...arguments);
    this.initializePage();
    this.initRTS();
  }

  initRTS() {
		// second param (reuseExistingInstance) is true, since RTS init triggered from route itself
		this.requestRtsInstance.initializeRTSConnection(this.journeyRequestId);

		this.router.on('routeWillChange', this.requestRtsInstance.resetJourneyRequestDetails);
		window.addEventListener('beforeunload', this.beforeUnloadListener);
	}

  @action
	onStickyStateChangeCB(state) {
    this.stickyState = state; // This is needed to track the sticky state when sidebar is toggled open/close
    const dynamicBannerOffset = document.querySelector('.dynamic-banner-container.has-content')?.offsetHeight || 0; // Height of dynamic banner if present
    const themeBannerOffset = document.querySelector('.fs-theme-banner')?.offsetHeight || 0; // Height of holiday theme banner if present
    
    const phaseList = document.querySelector('.phase-list'); // Root element for phase list
    const phaseListWrapper = document.querySelector('.phase-list-wrapper'); // Scrollable wrapper element for phase list
    const journeyMetaInfoWrapper = document.querySelector('.journey-meta-info-wrapper');

    const bannerTopOffset = dynamicBannerOffset + themeBannerOffset;
    const headerPlusBannerOffset = this.requestDetailsHeaderOffset + bannerTopOffset;

    run.later(() => {
      phaseListWrapper?.style.setProperty('height', `calc(100vh - ${headerPlusBannerOffset}px)`);
      journeyMetaInfoWrapper?.style.setProperty('height', `calc(100vh - ${headerPlusBannerOffset}px)`);

      // When sticky is true, we need to set the top property to the offset of the header + dynamic banner height
      // When sticky is false, we need to remove the top property
      if (state.isSticky) {
        phaseList?.style.setProperty('top', `${this.requestDetailsHeaderOffset}px`);
        journeyMetaInfoWrapper?.style.setProperty('top', `${this.requestDetailsHeaderOffset}px`);
      } else {
        phaseList?.style.removeProperty('top');
        journeyMetaInfoWrapper?.style.removeProperty('top');
      }
    }, 0);
	}

  @action
	addBannerListener() {
    const referenceList = [];
    // Setup observer for phase list wrapper
    const phaseListWrapper = document.querySelector('.phase-list-wrapper');
    if (!this.bannerListenerHash.phasesTracked && phaseListWrapper) {
      referenceList.push(phaseListWrapper);
      this.bannerListenerHash.phasesTracked = true;
    }

    // Setup observer for journey meta info wrapper
    const journeyMetaInfoWrapper = document.querySelector('.journey-meta-info-wrapper');
    if (!this.bannerListenerHash.journeyMetaInfoTracked && journeyMetaInfoWrapper) {
      referenceList.push(journeyMetaInfoWrapper);
      this.bannerListenerHash.journeyMetaInfoTracked = true;
    }

    const additionalTopSpacing = this.requestDetailsHeaderOffset;

    referenceList.forEach(el => {
      hookDynamicBannerBasedCalc([{
        el,
        skipHeaderHeight: true,
        setElmCustomProperty: 'height',
        heightCalcUnit: 'vh',
        additionalTopSpacing,
      }]);
    });
  }

  /**
   * This is a callback when the journey request status is updated via RTS callback
   * Logic: We need to check the last element of the requestStatusUpdates array and check 
   * if the status is different from the current status
   */
  @action
  onRequestStatusUpdate() {
    this.logger.info('[RTS] onStatus change callback', this.recentRequestStatusUpdate); 
    if (this.recentRequestStatusUpdate && !this.recentRequestStatusUpdate.isDifferentActor) {
      this.journeyRequest.set('status', this.recentRequestStatusUpdate.toStatus);
      this.requestRtsInstance.isPillVisible = false; // Dismiss the pill if the recent update is by the same actor and penultimate update was by different actor
    }
  }

  @action
	refreshModel() {    
    this.requestRtsInstance.setEntityReloadState(true, true);
		this.loadJourneyRequestDetails.perform(); // Refetch the journey request details
	}

  @action
	beforeUnloadListener() {
		this.destroyRTS();
	}

	@action
	destroyRTS(shouldCloseSocket = true) {
		try {
			this.requestRtsInstance.closeRTSConnection(shouldCloseSocket);
			this.router.off('routeWillChange', this.requestRtsInstance.resetJourneyRequestDetails);
			window.removeEventListener('beforeunload', this.beforeUnloadListener);
		} catch(error) {
			/* eslint-disable no-console */
			this.logger.error("Destroy RTS ERROR:", error.message);
		}
	}

  @action
  moveWorkspaceSuccessCallback() {
    this.loadJourneyRequestDetails.perform();
    this.showMoveWorkspaceModal = false;
  }

  @action
	updateModal() { 
    this.showMoveWorkspaceModal = false;
  }

  /**
   * This method initializes the page with the default values
   */
  @action
  initializePage() {
    this.activeTabIndex = 0; // Keep the journey progress tab active by default
    this.showSidebar = false;
    this.requestDetailsHeaderOffset = 0;
    this.tabs = A([
      { name: 'journey_progress', component: 'module-journeys/request-details/journey-progress' }, 
      { name: 'journey_details', component: 'module-journeys/request-details/journey-details' },
      { name: 'logs', component: 'module-journeys/request-details/journey-logs' },
    ]);
    this.loadJourneyRequestDetails.perform();
  }

  /**
   * This method is to toggle the sidebar showing the journey request meta data
   */
  @action
  toggleSidebar() {
    this.showSidebar = !this.showSidebar;
    if (this.showSidebar) {
      run.next(() => {
        this.onStickyStateChangeCB(this.stickyState);
        this.addBannerListener();
      });
    } else {
      this.bannerListenerHash.journeyMetaInfoTracked = false; // Reset the banner listener hash when sidebar is closed
    }
  }

  @action
  toggleMoveWorkspaceModal() {
    this.showMoveWorkspaceModal = !this.showMoveWorkspaceModal;
  }

  /**
   * Called on click of Cancel/Delete Journey button from journey details page
   * Renders the confirmation modal
   * @param {String} actionType 
   */
  @action
  confirmAndProceedAction(actionType) {
    this.journeyRequestActionMeta = {
      label: this.intl.t(`fs.journeys.journey_requests.${actionType}_journey`),
      type: actionType,
      cancelText: this.intl.t(`fs.journeys.journey_requests.dont_${actionType}`),
      submitText: this.intl.t(`fs.journeys.journey_requests.${actionType}_request`)
    };
    this.showConfirmationModal = true;
  }

  @action
  toggleTitleEditModal() {
    this.showTitleEditModal = !this.showTitleEditModal;
  }

  /**
   * Called on click of Confirm button from confirmation modal to cancel/delete journey
   */
  @action
  confirmCancelDeleteRequest() {
    const { type } = this.journeyRequestActionMeta;
    switch(type) {
      case 'cancel':
        this.cancelJourney.perform();
        break;
      case 'delete':
        this.deleteJourney.perform();
        break;
    }
    this.closeConfirmationModal();
  }

  /**
   * Called on click of Cancel button from confirmation modal
   * Closes the confirmation modal and resets the journeyRequestActionMeta
   */
  @action
  closeConfirmationModal() {
    this.journeyRequestActionMeta = null;
    this.showConfirmationModal = false;
  }

  /**
   * This method is to cancel the journey request
   * On successful cancellation, shows the success message and sets the isCancelled flag to true
   * On failure, shows the error message
   */
  @(task(function*() {
    let options = {
        method: 'POST'
    };
    try {
      yield this.fetch.request(`journeys/requests/${this.journeyRequest.displayId}/cancel`, options, '', 'journey')
      this.flashMessages.info(this.intl.t('fs.journeys.journey_requests.cancellation_in_progress_msg'));
      this.journeyRequest.set('status', STATUS_MAP.cancellation_in_progress);
    } catch(err) {
      this.journeyRequestService.redirectToDashboardIfFeatureIsRemoved.perform(err);
      this.exceptionHandler.handleException(err);
    }
  }).drop()) cancelJourney;

  /**
   * This method is to delete the journey request
   * On successful deletion, shows the success message and redirects to the journey list page
   */  
  @(task(function*() {
    let options = {
        method: 'DELETE',
    };
    try {
      yield this.fetch.request(`journeys/requests/${this.journeyRequest.displayId}`, options, '', 'journey');
      this.flashMessages.success(this.intl.t('fs.journeys.journey_requests.delete_in_progress_msg'));
      this.router.transitionTo('journeys.requests.view.index');
    } catch(err) {
      this.journeyRequestService.redirectToDashboardIfFeatureIsRemoved.perform(err);
      this.exceptionHandler.handleException(err);
    }
  }).drop()) deleteJourney;

  /** 
   *This method fetches the journey request details
   */
  @(task(function* () {
    try {
      /*
        To generate the custom field attributes in journey request model, we need to have the relevant form schema available to generate the field names as attribute keys. Since the form schema isn't available
        at this point, the custom field attributes in the model are not generated. In journey details tab, we will fetch the form schema and generate custom fields fragment in journey request model with values
        that come from the response json.
      */
      const response = yield this.fetch.request(`journeys/requests/${this.journeyRequestId}`, {}, '', 'journey');
      this.journeyRequestJsonData = response.journey_request;
      this.meta = response.meta;
      this.journeyRequestService.initializePrivileges(this.meta?.privileges);
      const journeyRequestRecord = this.store.peekRecord('journey-request', this.journeyRequestJsonData.id);
      if (journeyRequestRecord) {
        this.store.unloadRecord(journeyRequestRecord);
      }
      this.store.pushPayload(response);
      this.journeyRequest = this.store.peekRecord('journey-request', this.journeyRequestJsonData.id);
      window.scrollTo(0, 0);
      run.next(() => {
        this.requestDetailsHeaderOffset = getRequestDetailsHeaderOffset();
      });
      this.addBannerListener();
    } catch(err) {
      this.journeyRequestService.redirectToDashboardIfFeatureIsRemoved.perform(err);
      this.exceptionHandler.handleException(err);
      if (err.error_type === 'RESOURCE_NOT_FOUND' || err.error_type === 'ACCESS_DENIED') {
        const targetRoute = this.currentUser.hasAbility('view_journey_requests') ? 'journeys.requests.view.index' : 'dashboard.index';
        this.router.transitionTo(targetRoute);
      }
    }
  }).drop()) loadJourneyRequestDetails;

  willDestroy() {
    super.willDestroy(...arguments);
    this.destroyRTS();
		this.requestRtsInstance.closeRTSConnection(true);

    this.journeyRequestService.resetPrivileges();
  }
}

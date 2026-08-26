import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';
import { task } from 'ember-concurrency';
import { A } from '@ember/array';
import { ACTIVITY_TYPE_MAP, JOURNEY_ENTITY_STATUS_MAP as STATUS_MAP } from 'freshservice/constants/module-journeys';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';

const EDITABLE_JOURNEY_REQUEST_STATES = [
	STATUS_MAP.in_progress,
	STATUS_MAP.completed
];

const ASSIGNABLE_ACTIVITY_STATUS = [
	STATUS_MAP.to_be_initiated,  
  STATUS_MAP.in_progress
];

export default class ActivityAssignToComponent extends Component {
  @service intl;
  @service flashMessages;
  @service store;
  @service fetch;
  @service currentUser;
  @service exceptionHandler;
  @service('journey-request') journeyRequestService;

  @reads('args.allowReassignment') allowReassignment;
  @reads('args.journeyRequestId') journeyRequestId;
  @reads('args.journeyRequest') journeyRequest;
  @tracked revertSelection = false;
  @tracked manualOverrideConfirmation = false;
  /**
   * Disable the selection if the journey request is not editable or the activity is not assignable
   */
  get disableSelection() {
    return !this.journeyRequestService.canEditRequest 
    || this.args.bulkActionRequestInProgress 
    || !EDITABLE_JOURNEY_REQUEST_STATES.includes(this.journeyRequest?.status) 
    || (!this.args.showAsButton && !ASSIGNABLE_ACTIVITY_STATUS.includes(this.activity?.status));
  }

  get selectedActivities() {
    if (this.args.showAsButton) {
      return A(this.args.selectedActivities || []);
    }
    // For single activity case, return an array with just the activity
    return this.args.activity ? A([this.args.activity]) : A([]);
  }

  get activity() {
    return !this.args.showAsButton ? this.args.activity : null;
  }

  get selectedAssignee() {
    return !this.args.showAsButton ? this.args.assignee : null;
  }

  get isAgentOnlyAssignment() {
    return this.activity?.type === ACTIVITY_TYPE_MAP.service_request;
  }

  @action
  closeManualOverrideConfirmation() {
    this.manualOverrideConfirmation = false;
    this.revertSelection = true;
  }

  @(task(function* (agent, manualOverride = false) {
		try {
      this.args?.setBulkActionApiState?.(true);
      this.revertSelection = false;
      this.manualOverrideConfirmation = false;
      let url, options = {};
      // In case of bulk assignment
      if (this.args.showAsButton) { 
        url = `journeys/requests/${this.journeyRequestId}/activities`;
        options = {
          method: 'PATCH',
          body: {
            "assignee_id": agent?.id,
            "display_ids": this.selectedActivities.mapBy('displayId')
          }
        };
      } else { // In case of inline assignment
        const payload = {
          "assignee_id": agent?.id,
        };
        if (manualOverride) {
          payload.manual_override = true;
        }
        url = `journeys/requests/${this.journeyRequestId}/activities/${this.activity.displayId}`;
        options = {
          method: 'PATCH',
          body: {
            ...payload
          }
        };
      }
      const response = yield this.fetch.request(url, options, null, 'journey');
			// Update the assignee of the selected activities which were updated in the bulk action response
			let userJson = response && response.users?.[0];
      let user;
      if (userJson) { // Safe check but this should never happen
        this.store.pushPayload({ user: userJson });
        user = this.store.peekRecord('user', userJson.id);
      }

      if (response?.success_count > 0) {
        response?.journey_request_activities?.forEach((activity) => {
					const activityModel = this.selectedActivities.findBy('displayId', activity?.display_id);
					if (activityModel && user) {
						activityModel.set('assignee', user);
					}
				});
      }
      // If the bulk action response is handled, then the response is handled by the parent component
      if (this.args.handleBulkActionResponse) {
        this.args?.handleBulkActionResponse?.(response, 'assign');
      } else {
        this.activity && user && this.activity.set('assignee', user);
        this.flashMessages.success(this.intl.t('fs.journeys.journey_requests.activity_assign_success'));
      }
    } catch(err) {
      if (err?.error_code === 'manual_override_required') {
        this.manualOverrideConfirmation = true;
        return;
      }
      // reset on failure
      if (!this.args?.showAsButton) {
        this.revertSelection = true;
      }
      this.journeyRequestService.redirectToDashboardIfFeatureIsRemoved.perform(err);
      this.exceptionHandler.handleException(err);  
    } finally {
      this.args?.setBulkActionApiState?.(false);
    }
	}).drop()) assignActivity;
}

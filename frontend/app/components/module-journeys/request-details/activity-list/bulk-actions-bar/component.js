import Component from '@glimmer/component';
import { reads } from "macro-decorators";
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { API_URLS } from 'freshservice/constants/workspace/common';
import { tracked } from '@glimmer/tracking';
import { htmlSafe } from '@ember/template';
import {	
	ACTIVITY_TYPE_MAP,
	JOURNEY_ENTITY_STATUS_MAP
} from 'freshservice/constants/module-journeys';

const SKIPPABLE_STATUSES = [JOURNEY_ENTITY_STATUS_MAP.in_progress, JOURNEY_ENTITY_STATUS_MAP.completed];
const REASSIGNABLE_STATUSES = [JOURNEY_ENTITY_STATUS_MAP.in_progress, JOURNEY_ENTITY_STATUS_MAP.completed];
const REMINDER_ELIGIBLE_STATUSES = [JOURNEY_ENTITY_STATUS_MAP.in_progress, JOURNEY_ENTITY_STATUS_MAP.completed];

const BULK_ACTION_SUCCESS_MSG_MAP = {
	reminder: 'fs.journeys.journey_requests.bulk_actions.reminder_success',
	skip: 'fs.journeys.journey_requests.bulk_actions.skip_success',
	assign: 'fs.journeys.journey_requests.bulk_actions.assign_success'
};
const BULK_ACTION_FAILURE_MSG_MAP = {
	reminder: 'fs.journeys.journey_requests.bulk_actions.reminder_failure',
	skip: 'fs.journeys.journey_requests.bulk_actions.skip_failure',
	assign: 'fs.journeys.journey_requests.bulk_actions.assign_failure'
};

export default class BulkActionsBarComponent extends Component {
	@service intl;
	@service flashMessages;
	@service store;
	@service fetch;
	@service currentUser;
	@service exceptionHandler;
	@service('journey-request') journeyRequestService;

  @reads ('args.selectedActivities') selectedActivities;
  @reads ('args.activityList') activityList;
	@reads ('args.journeyRequest') journeyRequest;
	@reads('args.journeyRequest.displayId') journeyRequestId;
	@tracked showBulkFailureModel;
	@tracked failedRequestErrors;
	@tracked bulkFailureModalTitle;
	@tracked bulkActionRequestInProgress;

	get hasEditPrivilege() {
    return this.journeyRequestService.canEditRequest;
  }

	get canSendReminder() {
		return this.hasEditPrivilege && REMINDER_ELIGIBLE_STATUSES.includes(this.journeyRequest.status);
	}

	get canSkipActivities() {
		return this.hasEditPrivilege && SKIPPABLE_STATUSES.includes(this.journeyRequest.status);
	}

	get canReassign() {
		return this.hasEditPrivilege && REASSIGNABLE_STATUSES.includes(this.journeyRequest.status);
	}

	get requesterSearchUrl() {
		return API_URLS.SEARCH_REQUESTER_URL;
	}

	// If all selected activities are form_task or plain_task
	get isAllFormOrPlainTask() {
		return this.checkActivityTypes([ACTIVITY_TYPE_MAP.form, ACTIVITY_TYPE_MAP.task]);
	}

	get isAnySRActivitySelected() {
		return this.selectedActivities.some(activity => activity.type === ACTIVITY_TYPE_MAP.service_request);
	}

	get isAnyEmailTaskSelected() {
		return this.selectedActivities.some(activity => activity.type === ACTIVITY_TYPE_MAP.email);
	}

	/*
		Disable bulk assign if the selected activities are not all of the same type
		Allow mixing form_task and plain_task types
	*/
	get disableBulkAssign() {
		return !this.isAllFormOrPlainTask || this.bulkActionRequestInProgress;
	}

	get disableBulkSendReminder() {
		return this.isAnyEmailTaskSelected || this.isAnySRActivitySelected || this.bulkActionRequestInProgress;
	}

	get disableBulkSkipActivities() {
		return this.bulkActionRequestInProgress;
	}

	/**
	 * Used to show the indeterminate state of the select all checkbox
	 */
  get isPartialSelected() {
		return this.selectedActivities?.length > 0 && (this.selectedActivities?.length < this.activityList?.length);
	}

	/**
	 * This is to disable the bulk actions when the bulk action API is in progress
	 * Since assign-to is in a separate component, created a callback to set the state
	 * @param {Boolean} state 
	 */
	@action
	setBulkActionApiState(state) {
		this.bulkActionRequestInProgress = state;
	}

	// Check if all selected activities are of the given type
	checkActivityTypes(types) {
		return this.selectedActivities.every(activity => 
			types.includes(activity.type)
		);
	}

	handleException(e) {
		const errors = e?.errors || [];
		if (errors.length) {
			this.exceptionHandler.handleException(errors);
		} else {
			this.flashMessages.danger(e.message || this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	/**
	 * This method is used to format the error messages for the failed requests
	 * to get the corresponding error title and mapped with the failed error models
	 */
	formatErrorMessages(errors) {
		errors.forEach((error) => {
			error.title = htmlSafe(error.message);
			error.failedActivities = error.display_ids.map((id) => {
				return this.selectedActivities.findBy('displayId', id);
			});
			error.message = htmlSafe(error.message);
		});

		return errors;
	}

	/**
	 * Handles the response from bulk actions like assign, skip etc.
	 * Shows error messages if there are any failed requests
	 * Shows success message if all requests succeed
	 * @param {Object} response - The response from the bulk action API
	 */
	@action
	handleBulkActionResponse(response, actionType) {
		this.setBulkActionApiState(false);
		this.bulkFailureModalTitle = this.intl.t(BULK_ACTION_FAILURE_MSG_MAP[actionType], { count: response?.failed_count });
		if (response?.errors?.length) {
			let messagesList = [];			
			this.failedRequestErrors = this.formatErrorMessages(response?.errors || []);
			messagesList = [
				{
					text: htmlSafe(this.intl.t('fs.journeys.journey_requests.bulk_action_failure_msg', { count: response?.failed_count }))
				},
				{
					link: {
						text: this.intl.t('fs.journeys.journey_requests.view_failed_details'),
						action: () =>  {
							this.showBulkFailureModel = true;
						},
					},
				}
			];
			this.flashMessages.danger(null, { messages: messagesList, sticky: true, class: 'bulk-action-failure-toast' });
		} 
		if (response?.success_count > 0) {
			this.flashMessages.success(this.intl.t(BULK_ACTION_SUCCESS_MSG_MAP[actionType], { count: response?.success_count }));

			if (actionType === 'skip') {
				response?.journey_request_activities?.forEach((activity) => {
					const activityModel = this.selectedActivities.findBy('displayId', activity?.display_id);
					if (activityModel) {
						activityModel.set('status', activity?.status);
					}
				});
			}
		}
		// Clear the selected activities
		this.args.resetSelection?.();
	}

	@(task(function* () {
		try {
			this.setBulkActionApiState(true);
			const response = yield this.fetch.request(`journeys/requests/${this.journeyRequestId}/activities/reminder`, {
				method: 'POST',
				body: {
					display_ids: this.selectedActivities.mapBy('displayId')
				}
			}, null, 'journey');
			this.handleBulkActionResponse(response, 'reminder');
		} catch (err) {
			this.journeyRequestService.redirectToDashboardIfFeatureIsRemoved.perform(err);
			this.handleException(err);
		} finally {
			this.setBulkActionApiState(false);
		}
	}).drop()) bulkSendActivityReminder;

	@(task(function* () {
		try {
			this.setBulkActionApiState(true);
			const response = yield this.fetch.request(`journeys/requests/${this.journeyRequestId}/activities/skip`, {
				method: 'POST',
				body: {
					display_ids: this.selectedActivities.mapBy('displayId')
				}
			}, null, 'journey');
			this.handleBulkActionResponse(response, 'skip');	
		} catch(err) {
			this.journeyRequestService.redirectToDashboardIfFeatureIsRemoved.perform(err);
			this.handleException(err);
		} finally {
			this.setBulkActionApiState(false);
		}

	}).drop()) bulkSkipActivities;

}

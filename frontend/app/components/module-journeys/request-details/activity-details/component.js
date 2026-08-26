import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { htmlSafe } from '@ember/template';
import { reads } from "macro-decorators";
import { task } from 'ember-concurrency';
import { ACTIVITY_TYPE_MAP, JOURNEY_ENTITY_STATUS_MAP } from 'freshservice/constants/module-journeys';
import { openUrl } from 'freshservice/utils/common';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { JOURNEY_REQUEST_ACTIVITY_PERMISSION_MAP as PERMISSION_MAP } from 'freshservice/constants/module-journeys';

const ACTIVITY_DETAILS_SECTION_BY_ID = {
  details: { 
    title_key: 'fs.journeys.journey_requests.activities.details_section',
    shouldShow: () => true 
  },
  journey_data: {
    title_key: 'fs.journeys.journey_requests.activities.journey_data_section',
    shouldShow: () => true 
  },
  triggers_and_conditions: {
    title_key: 'fs.journeys.journey_requests.activities.triggers_conditions_section',
    shouldShow: (activity) => activity.trigger || activity.conditions?.conditions?.length
  },
  journey_request: {
    title_key: 'fs.journeys.journey_requests.activities.journey_request_section',
    shouldShow: (activity, showJourneyRequestSection) => showJourneyRequestSection
  }
};

const SKIPPABLE_ACTIVITY_STATUSES = [
  JOURNEY_ENTITY_STATUS_MAP.to_be_initiated,
  JOURNEY_ENTITY_STATUS_MAP.in_progress
];

const ACTIVITIES_WITH_REMINDER = [ ACTIVITY_TYPE_MAP.form,  ACTIVITY_TYPE_MAP.task ];

const DATA_FORM_FIELD_CLASS = 'ACTIVITY_FORM';
const SERVICE_FORM_FIELD_CLASS = 'SERVICE_FORM';

export default class ActivityDetailsComponent extends Component {
  @service intl;
  @service fetch;
  @service flashMessages;
  @service store;
  @service router;
  @service exceptionHandler;
  @service('journey-request') journeyRequestService;

  @reads('args.journeyRequestId') journeyRequestId;

  @tracked activityId = this.args.activityId;
  @tracked activityDetails;
  @tracked hasAccessToViewSR;
  @tracked showUnderlyingEntityDetails = false;
  @tracked activityJourneyData = [];
  @tracked activityDetailSections = [];
  @tracked meta;
  @tracked showFetchTicketApiError;
  @tracked taskFormConfig;  // refers to data form only in form type activity
  @tracked isServiceFormPresent;
  @tracked isJourneyDataLoaded;
  @tracked journeyRequest; // Journey request details for the section

  constructor() {
    super(...arguments);
    this.initializePage();
  }

  get hasActivityEditPrivilege() {
    return this.journeyRequestService.canEditRequest;
  }

  /**
   * Array of permissions for the current user on the activity 
   * to skip or update the activity
   */
  get permissions() {
    return this.meta?.permissions;
  }

  get isDataLoading() {
    const baseLoading = this.fetchActivityDetails.isRunning || this.fetchSRDetails.isRunning || this.fetchTaskFormConfig.isRunning;
    const journeyRequestLoading = this.args.showJourneyRequestSection && this.loadJourneyRequest.isRunning;
    return baseLoading || journeyRequestLoading;
  }

  get canSkipActivity() {
    if (!this.hasActivityEditPrivilege || !this.permissions?.includes(PERMISSION_MAP.can_skip)) {
      return false;
    }
    return !this.activityDetails.isMandatory && SKIPPABLE_ACTIVITY_STATUSES.includes(this.activityDetails.status);
  }

  get disableSkipActivity() {
    return this.skipActivity.isRunning;
  }

  get showSendReminder() {
    if (!this.hasActivityEditPrivilege || !ACTIVITIES_WITH_REMINDER.includes(this.activityDetails.type)) {
      return false;
    }
    return this.activityDetails.assigneeId && this.activityDetails.status === JOURNEY_ENTITY_STATUS_MAP.in_progress;
  }

  get triggerInfo() {
    if (this.activityDetails.trigger) {
      return htmlSafe(this.intl.t("fs.journeys.journey_requests.activities.trigger_info", { activity_title: this.activityDetails.trigger?.activity_name }));
    }
    return null;
  }

  get isUnderlyingEntityNotCreatedOrDeleted() {
    const isUnderlyingEntityModuleSpecific = [ACTIVITY_TYPE_MAP.task, ACTIVITY_TYPE_MAP.form, ACTIVITY_TYPE_MAP.service_request, ACTIVITY_TYPE_MAP.approval].includes(this.activityDetails.type); // Only task, form, service request, and approval activities have underlying entities
    const { to_be_initiated, skipped, cancelled } = JOURNEY_ENTITY_STATUS_MAP; // Statuses that indicate that the underlying entity is not created or deleted
    // If the status is to_be_initiated or skipped, or the underlying entity is hot created and 
    // the status is cancelled and is marked as deleted, then the underlying entity is deleted
    if (isUnderlyingEntityModuleSpecific) {
      return [to_be_initiated, skipped].includes(this.activityDetails?.status) || (this.activityDetails?.data?.deleted && this.activityDetails?.status === cancelled);
    }
    return false;
  }

  get resolvedJourneyRequest() {
    return this.args.journeyRequest || this.journeyRequest;
  }

  @action
  initializePage() {
    this.activityDetails = {};
    this.meta = {};
    this.isServiceFormPresent = false;
    this.isJourneyDataLoaded = false;
    this.journeyRequest = null;
    this.fetchActivityDetails.perform();
    this.loadActivityJourneyData.perform();
    if (this.args.showJourneyRequestSection) {
      this.loadJourneyRequest.perform();
    }
  }

  initializeSections() {
    this.activityDetailSections = [];
    const showJourneyRequestSection = this.args.showJourneyRequestSection;
    Object.keys(ACTIVITY_DETAILS_SECTION_BY_ID).forEach(sectionId => {
      const section = ACTIVITY_DETAILS_SECTION_BY_ID[sectionId];
      if (section.shouldShow(this.activityDetails, showJourneyRequestSection)) {
        this.activityDetailSections.push({ id: sectionId, heading: this.intl.t(section.title_key)});
      }
    });
  }

  createUserObj(userObj = {}) {
    let { id, firstName, lastName, name, primaryEmail, email, phone, mobile } = userObj;

    lastName = lastName || '';
    primaryEmail = primaryEmail ? `<${primaryEmail}>` : (email ? `<${email}>` : '');
    phone = (phone || mobile) ? `(${(phone || mobile)})` : '';
    
    const value = (firstName && lastName) ? `${firstName} ${lastName}` : name;

    return {
      details: `${value} ${primaryEmail || phone}`,
      email: primaryEmail,
      id: parseInt(id),
      value
    };
  }

  @(task(function* () {
    yield this.store.findRecord('ticket', this.activityDetails.data?.displayId)
      .then(() => {
        this.hasAccessToViewSR = true;
        this.showFetchTicketApiError = false;
      })
      .catch((err) => {
        const error = err.errors?.[0];
        if (error?.status === HTTP_STATUS_CODES.Forbidden) {
          this.hasAccessToViewSR = false;
        } else {
          this.showFetchTicketApiError = true;
        }
      });
  }).drop()) fetchSRDetails;

  @(task(function* () {
      try {
        const formConfig = yield this.fetch.request(`employee_journeys/tasks/${this.activityDetails.data?.displayId}/form`);
        this.isServiceFormPresent = formConfig.fields.some(field => field.field_class === SERVICE_FORM_FIELD_CLASS);

        if (!this.isServiceFormPresent) {
          const taskFormConfig = formConfig.fields.find(field => field.field_class === DATA_FORM_FIELD_CLASS);
          taskFormConfig.fields?.forEach(field => {  // From BE, the data form itself is configured as a field. So, we need to set the parent of top level fields to null since we can't render the form itself as field. Else, Ember store throws error that the parent field doesn't exist.
            field.parent_id = null;
          });
          this.taskFormConfig = taskFormConfig;
        }
        
      } catch (e) {
        this.exceptionHandler.handleException(e);
      }
    }).restartable()) fetchTaskFormConfig;
  
  handleEmptyJourneyData() {
    // Remove the journey_data section if there is no journey data
    if (!this.activityJourneyData?.length > 0 && this.isJourneyDataLoaded) {
      this.activityDetailSections = this.activityDetailSections.filter(section => section.id !== 'journey_data');
    }
  }

  @(task(function* () {
    try {
      const response = yield this.fetch.request(`journeys/requests/${this.journeyRequestId}/activities/${this.activityId}`, '', '', 'journey');
      const activityJson = response.journey_request_activity;
      this.meta = response.meta;

      this.store.pushPayload({
        'journey-request-activity': activityJson,
        'user': response.users
      });

      this.activityDetails = this.store.peekRecord('journey-request-activity', activityJson.id);

      if (!this.isUnderlyingEntityNotCreatedOrDeleted) { 
        if (this.activityDetails.type === ACTIVITY_TYPE_MAP.service_request && this.activityDetails.data?.displayId && !this.isUnderlyingEntityNotCreatedOrDeleted) { // Add check for isUnderlyingEntityNotCreatedOrDeleted
          this.fetchSRDetails.perform();
        } else if (this.activityDetails.type === ACTIVITY_TYPE_MAP.form && this.activityDetails.data?.displayId && !this.isUnderlyingEntityNotCreatedOrDeleted) {
          this.fetchTaskFormConfig.perform();
        }
      }

      if (this.activityDetails.assigneeId) {
        const userObj = this.createUserObj(this.activityDetails.assignee);
        // This is to avoid the model being in a dirty state and changed state on initial load itself
        this.store.push({
          data: {
            id: `${this.activityDetails.id}`,
            type: 'journey-request-activity',	
            attributes: {
              assigneeId: userObj
            }
          }
        });
      }
      this.initializeSections();
      this.handleEmptyJourneyData();
    } catch (err) {
      this.journeyRequestService.redirectToDashboardIfFeatureIsRemoved.perform(err);
      this.exceptionHandler.handleException(err);
    }
  }).drop()) fetchActivityDetails;

  @(task(function* () {
    try {
      this.activityJourneyData = yield this.fetch.request(`journeys/requests/${this.journeyRequestId}/activities/${this.activityId}/journey_data`, '', '', 'journey');
      this.isJourneyDataLoaded = true;
      this.handleEmptyJourneyData();
    } catch (err) {
      this.journeyRequestService.redirectToDashboardIfFeatureIsRemoved.perform(err);
      this.exceptionHandler.handleException(err);
    }
  }).drop()) loadActivityJourneyData;

  @(task(function* () {
    try {
      const response = yield this.fetch.request(`journeys/requests/${this.journeyRequestId}`, {}, '', 'journey');
      this.store.pushPayload(response);
      this.journeyRequest = this.store.peekRecord('journey-request', response.journey_request.id);
      if (response.meta?.privileges) {
        this.journeyRequestService.initializePrivileges(response.meta.privileges);
      }
    } catch (err) {
      this.journeyRequestService.redirectToDashboardIfFeatureIsRemoved.perform(err);
      this.exceptionHandler.handleException(err);
    }
  }).drop()) loadJourneyRequest;

  @action
  hideActivityDetailsModal() {
    this.activityDetails.rollbackAttributes();
    this.args.closeActivityDetailsModal?.();
  }

  @action
  onActivityDetailsUpdate() {
    const { displayId, updatedValues } = this.args.updatedActivityData;
    // Check if updates are for the current activity which is in view and update the activity details
    if (displayId === this.activityDetails.displayId) {
      this.activityDetails.set('status', updatedValues.status);
    }
  }

  /**
   * Posts a message to React component to trigger table row update
   * Uses the messagePort from render-react-component for communication
   * Handles assignee enhancement from API response if provided
   * @param {Object} updatedValues - Object with updated field values (e.g., { status: 'SKIP_IN_PROGRESS', assigneeId: 123 })
   * @param {Object} response - API response containing assignee/user info (optional, used to enhance assignee info)
   */
  @action
  postMessageToReact(updatedValues = {}, response = null) {
    if (!this.args?.messagePort) {
      console.warn('[ActivityDetails] messagePort not available, cannot send message to React');
      return;
    }
    
    // Enhance updatedValues with assignee info from response if assigneeId was updated
    const enhancedUpdatedValues = { ...updatedValues };
    if (updatedValues.assigneeId !== undefined && response) {
      const assigneeId = updatedValues.assigneeId;
      if (assigneeId !== null && response.users && Array.isArray(response.users)) {
        const user = response.users.find(u => u.id === assigneeId);
        if (user) {
          enhancedUpdatedValues.assignee = user;
        }
      } else if (assigneeId === null) {
        enhancedUpdatedValues.assignee = null;
      }
    }
    
    const messageData = {
      action: 'dataShared',
      payload: {
        type: 'journey-activity-updated',
        activityId: this.activityDetails.id,
        displayId: this.activityDetails.displayId,
        journeyRequestId: this.journeyRequestId,
        updatedValues: enhancedUpdatedValues, // Send enhanced values with assignee info included
      }
    };
    
    console.log('[ActivityDetails] Posting message to React via messagePort:', messageData);
    
    this.args.messagePort.postMessage(messageData);
  }

  @action
  handleActivityTitleClick() {
    if (this.activityDetails.type === ACTIVITY_TYPE_MAP.service_request) {
      openUrl('tickets', this.activityDetails.data?.displayId, true);
      return;
    } else if (this.activityDetails.type === ACTIVITY_TYPE_MAP.form && this.isServiceFormPresent) {
      window.open(`/support/journeys/requests/${this.journeyRequestId}/activities/${this.activityId}/tasks/${this.activityDetails.data?.displayId}/sr_form`, "_blank");
      return;
    }

    this.showUnderlyingEntityDetails = true;
  }
  
  @action
  handleBackBtnClick() {
    this.showUnderlyingEntityDetails = false;
  }

  @(task(function* () {
    try {
      yield this.fetch.request(`journeys/requests/${this.journeyRequestId}/activities/${this.activityDetails.displayId}/skip`, {
        method: 'POST'
      }, '', 'journey');

      this.flashMessages.success(htmlSafe(this.intl.t('fs.journeys.journey_requests.activities.skip_success_msg', { activity_title: this.activityDetails.title })));
      
      this.activityDetails.set('status', JOURNEY_ENTITY_STATUS_MAP.skip_in_progress);
      
      this.postMessageToReact({ status: JOURNEY_ENTITY_STATUS_MAP.skip_in_progress });
      
      this.args.closeActivityDetailsModal?.();
    } catch (err) {
      this.journeyRequestService.redirectToDashboardIfFeatureIsRemoved.perform(err);
      this.exceptionHandler.handleException(err);
    }
  }).drop()) skipActivity;

}

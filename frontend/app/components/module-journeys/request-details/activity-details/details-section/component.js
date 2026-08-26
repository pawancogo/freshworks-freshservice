import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { reads } from "macro-decorators";
import { inject as service } from '@ember/service';
import { set, action } from '@ember/object';
import { task } from 'ember-concurrency';
import { underscore } from '@ember/string';
import { htmlSafe } from '@ember/template';
import { JOURNEY_ENTITY_STATUS_MAP, ACTIVITY_TYPE_MAP } from 'freshservice/constants/module-journeys';
import { API_URLS } from 'freshservice/constants/workspace/common';
import { helpdeskDateFormats } from 'freshservice/constants/date-time';
import moment from 'moment';

const EDITABLE_ACTIVITY_STATUSES = [
  JOURNEY_ENTITY_STATUS_MAP.to_be_initiated,
  JOURNEY_ENTITY_STATUS_MAP.in_progress
];

export default class ActivityDetailsSectionComponent extends Component {
  @service fetch;
  @service currentAccount;
  @service intl;
  @service flashMessages;
  @service router;
  @service store;
  @service exceptionHandler;
  @service('journey-request') journeyRequestService;

  @reads('args.activity') activity;
  @reads('args.journeyRequestId') journeyRequestId;
  @reads('args.hasAccessToViewSR') hasAccessToViewSR;
  @reads('args.isServiceFormPresent') isServiceFormPresent;

  @tracked isFieldUpdated = false;
  @tracked assignee;
  @tracked dueDate;
  @tracked manualOverrideConfirmation = false;

  get hasActivityEditPrivilege() {
    return this.journeyRequestService.canEditRequest;
  }
  
  get disableUpdateButton() {
    return this.updateActivity.isRunning || !this.isFieldUpdated;
  }

  get requesterSearchUrl() {
    return API_URLS.SEARCH_REQUESTER_URL;
  }

  get disableActivityEdit() {
    return this.isSRTypeActivity || this.isEmailTypeActivity || this.isApprovalTypeActivity || !this.hasActivityEditPrivilege || !EDITABLE_ACTIVITY_STATUSES.includes(this.activity.status);
  }

  get isActivityNotInitiated() {
    return this.activity.status === JOURNEY_ENTITY_STATUS_MAP.to_be_initiated;
  }

  get showActivityRedirection() {
    return this.activity.status !== JOURNEY_ENTITY_STATUS_MAP.to_be_initiated;
  }

  get disableActivityRedirection() {
    return this.isSRTypeActivity && this.showActivityRedirection && !this.hasAccessToViewSR;
  }

  get showHumanDisplayId() {
    return this.showActivityRedirection && this.activity.type !== ACTIVITY_TYPE_MAP.email && this.activity.type !== ACTIVITY_TYPE_MAP.approval;
  }

  get isEmailTypeActivity() {
    return this.activity.type === ACTIVITY_TYPE_MAP.email;
  }

  get isApprovalTypeActivity() {
    return this.activity.type === ACTIVITY_TYPE_MAP.approval;
  }

  get isSRTypeActivity() {
    return this.activity.type === ACTIVITY_TYPE_MAP.service_request;
  }

  get showAssigneeInfoInActivityCard() {
    return !this.isSRTypeActivity || this.activity.status === JOURNEY_ENTITY_STATUS_MAP.to_be_initiated;
  }

  get showOpenEntityInNewTabIcon() {
    return this.isSRTypeActivity || this.isServiceFormPresent;
  }

  get dueDateFieldOptions() {
    return {
      dateFormat: helpdeskDateFormats[this.currentAccount.dateFormat],
      allowClear: false,
      minDate: moment(this.activity.createdAt).startOf('day')
    }
  }

  get underlyingEntityAssignee() {
    const entityData = this.activity.data;
    const assigneeName = entityData?.assignee?.name;
    if (this.activity.type === ACTIVITY_TYPE_MAP.service_request) {
      return assigneeName || entityData?.group?.name;
    }
    return assigneeName;
  }

  get activityData() {
    return this.activity.data;
  }

  get isTicketAssigneePresent() {
    return this.activityData?.responder?.name || this.activityData?.group?.name;
  }

  get ticketAgentGroup() {
    return this.activityData?.group?.name || this.intl.t("fs.common.none");
  }

  get ticketAssignee() {
    return this.activityData?.responder?.name || this.intl.t("fs.common.none");
  }

  get noEntityStateInfo() {
    if (this.args.isUnderlyingEntityNotCreatedOrDeleted) {
      const { service_request, form, task, approval } = ACTIVITY_TYPE_MAP;
      const { to_be_initiated, skipped } = JOURNEY_ENTITY_STATUS_MAP;
      let key = '';
      if (this.activity.type === service_request) {
        key = 'ticket_';
      } else if (this.activity.type === form || this.activity.type === task) {
        key = 'task_';
      } else if (this.activity.type === approval) {
        key = 'approval_';
      }
      key +=  [to_be_initiated, skipped].includes(this.activity.status) ? 'not_created' : 'is_deleted';

      return {
        label: this.intl.t(`fs.journeys.journey_requests.activities.${key}`),
      };
    }
    return null;
  }

  @action
	formFieldChange(model, propertyName, value) {
		set(model, propertyName, value);
    this.isFieldUpdated = true;
	}

  @action
  closeManualOverrideConfirmation() {
    this.manualOverrideConfirmation = false;
  }

  @(task(function* (model, manualOverride = false) {
    const changedAttributes = this.activity.changedAttributes() || {};
    const changedAttributeKeys = Object.keys(changedAttributes);
    const activityPayload = {};
    const updatedAttributes = {};
    const serializedData = this.activity.serialize();
    this.manualOverrideConfirmation = false;

    changedAttributeKeys.forEach(attr => {
      const attrKey = underscore(attr);
      const attrValue = serializedData[attrKey];
      activityPayload[attrKey] = attrValue;
      updatedAttributes[attr] = attrValue;
    });

    if (manualOverride) {
      activityPayload.manual_override = true;
    }
    
    let options = {
      method: 'PATCH',
      body: {
        ...activityPayload
      }
    };

    try {
      const response = yield this.fetch.request(`journeys/requests/${this.journeyRequestId}/activities/${this.activity.displayId}`, options, '', 'journey');

      this.flashMessages.success(htmlSafe(this.intl.t('fs.journeys.journey_requests.activities.activity_update_success_msg', { activity_title: this.activity.title })));
      this.activity.setProperties(updatedAttributes);

      this.args.postMessageToReact?.(updatedAttributes, response);
      
      this.args.closeActivityDetailsModal?.();
    } catch (err) {
      if (err?.error_code === 'manual_override_required') {
        this.manualOverrideConfirmation = true;
        return;
      }
      this.exceptionHandler.handleException(err);
    }
  }).drop()) updateActivity;
}

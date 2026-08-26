import { create, isVisible, text, value, is, hasClass, attribute, clickable } from 'ember-cli-page-object';

const activityDetailsForm = '[data-test-id="activity-details-form"]';
const assignedToLabel = '[data-test-field-name="assigneeId"] .form-field--label';
const emptyAssignedToValue = '[data-test-field-name="assigneeId"] .ember-power-select-placeholder';
const assignedToValue = '[data-test-field-name="assigneeId"] .ember-power-select-selected-item';
const assignedToTrigger = '[data-test-field-name="assigneeId"] .ember-basic-dropdown-trigger';
const ticketAssignedToValue = '[data-test-id="ticket-assignee-value"]';
const emptyDueDateLabel = '[data-test-id="empty-due-date-label"]';
const emptyDueDateValue = '[data-test-id="empty-due-date-value"]';
const dueDateCalendarIcon = '[data-test-id="calendar-icon"]';
const dueDateFieldLabel = '[data-test-field-name="dueDate"] .form-field--label';
const dueDateFieldInput = '[data-test-field-name="dueDate"] input';
const statusLabel = '[data-test-id="status-label"]';
const statusValue = '[data-test-id="status-value"]';
const typeLabel = '[data-test-id="type-label"]';
const typeValue = '[data-test-id="type-value"]';
const typeIcon = '[data-test-id="type-icon"]';
const mandatoryCheckboxLabel = '[data-test-id="mandatory-activity-label"]';
const mandatoryCheckbox = '[data-test-id="mandatory-activity-checkbox"]';
const updateButton = '[data-test-id="activity-update-btn"]';
const typeIconCard = '[data-test-id="activity-type-icon-card"]';
const pendingActivityTitle = '[data-test-id="pending-activity-title"]';
const activityTitleWithRedirect = '[data-test-id="activity-title"]';
const activityDisplayId = '[data-test-id="activity-display-id"]';
const redirectIcon = '[data-test-id="redirect-icon"]';
const activityRedirectBtn = '[data-test-id="activity-redirect-btn"]';
const cardAssignedToLabel = '[data-test-id="card-assigned-to-label"]';
const cardAssignedToValue = '[data-test-id="card-assigned-to-value"]';
const requesterLabel = '[data-test-id="requester-label"]';
const requesterName = '[data-test-id="requester-name"]';
const requestedForLabel = '[data-test-id="requested-for-label"]';
const requestedForName = '[data-test-id="requested-for-name"]';
const srViewDisabledAlertIcon = '[data-test-id="alert-icon"]';
const srViewDisabledMsg = '[data-test-id="sr-view-disabled-msg"]';
const manualOverrideConfirmationModal = '[data-test-id="confirmation-side-modal-content"]';
const emptyStateMsg = '.activity-card-empty-state .empty-state-msg';

export default create({
  isActivityDetailsFormVisible: isVisible(activityDetailsForm),
  assignedToLabel: text(assignedToLabel),
  assignedToValue: text(assignedToValue),
  ticketAssignedToValue: text(ticketAssignedToValue),
  emptyAssignedToValue: text(emptyAssignedToValue),
  isAssignedToDisabled: attribute('aria-disabled', assignedToTrigger),
  emptyDueDateLabel: text(emptyDueDateLabel),
  emptyDueDateValue: text(emptyDueDateValue),
  isDueDateCalendarIconVisible: isVisible(dueDateCalendarIcon),
  dueDateFieldLabel: text(dueDateFieldLabel),
  dueDateFieldValue: value(dueDateFieldInput),
  isDueDateFieldDisabled: attribute('disabled', dueDateFieldInput),
  statusLabel: text(statusLabel),
  statusValue: text(statusValue),
  typeLabel: text(typeLabel),
  typeValue: text(typeValue),
  isTypeIconVisible: isVisible(typeIcon),
  mandatoryCheckboxLabel: text(mandatoryCheckboxLabel),
  isMandatoryChecked: is(':checked', mandatoryCheckbox),
  isUpdateButtonVisible: isVisible(updateButton),
  clickUpdateBtn: clickable(updateButton),
  isUpdateBtnDisabled: attribute('disabled', updateButton),
  isTypeIconCardVisible: isVisible(typeIconCard),
  pendingActivityTitle: text(pendingActivityTitle),
  isPendingActivityTitle: isVisible(pendingActivityTitle),
  activityTitleWithRedirect: text(activityTitleWithRedirect),
  isActivityTitleRedirectable: isVisible(activityTitleWithRedirect),
  clickActivityTitleWithRedirect: clickable(activityTitleWithRedirect),
  activityDisplayId: text(activityDisplayId),
  isRedirectIconVisible: isVisible(redirectIcon),
  isActivityRedirectionDisabled: hasClass('disable-redirect-btn', activityRedirectBtn),
  cardAssignedToLabel: text(cardAssignedToLabel),
  isCardAssignedToLabelVisible: isVisible(cardAssignedToLabel),
  cardAssignedToValue: text(cardAssignedToValue),
  requesterLabel: text(requesterLabel),
  requesterName: text(requesterName),
  requestedForLabel: text(requestedForLabel),
  requestedForName: text(requestedForName),
  isSRViewDisabledAlertIconVisible: isVisible(srViewDisabledAlertIcon),
  srViewDisabledMsg: text(srViewDisabledMsg),
  isManualOverrideConfirmationModalVisible: isVisible(manualOverrideConfirmationModal),
  emptyStateMsg: text(emptyStateMsg)
});

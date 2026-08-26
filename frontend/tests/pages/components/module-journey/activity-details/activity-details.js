import { create, isVisible, text, attribute, clickable, collection } from 'ember-cli-page-object';

const activityModal = '.activity-edit-form-container';
const activityModalHeader = '[data-test-id="activity-modal-title"]';
const activityActionsMenuBtn = '[data-test-id="activity-actions-trigger"]';
const sendReminderMenuItem = '[data-test-id="send-reminder-menu"]';
const sendReminderMenuIcon = '[data-test-id="send-reminder-menu-icon"]';
const sendReminderLabel = '[data-test-id="send-reminder-label"]';
const reminderSentMenuIcon = '[data-test-id="reminder-sent-menu-icon"]';
const skipActivityMenuItem = '[data-test-id="skip-activity-menu-item"]';
const skipActivityIcon = '[data-test-id="skip-activity-icon"]';
const skipActivityLabel = '[data-test-id="skip-activity-label"]';
const sendReminderBtn = '[data-test-id="send-reminder-button"]';
const sendReminderBtnIcon = '[data-test-id="send-reminder-button-icon"]';
const reminderSentBtnIcon = '[data-test-id="reminder-sent-button-icon"]';
const detailsSectionHeading = '[data-test-id="details-section-heading"]';
const journeyDataSectionHeading = '[data-test-id="journey_data-section-heading"]';
const triggersAndConditionsSectionHeading = '[data-test-id="triggers_and_conditions-section-heading"]';
const accordionTrigger = '[data-test-id="ui-accordion-trigger"]';
const modalFooter = '[data-test-id="activity-edit-form-footer"]';
const modalCancelButton = '[data-test-id="modal-cancel"]';
const backButton = '[data-test-id="back-btn"]';
const journeyRequestSectionHeading = '[data-test-id="journey_request-section-heading"]';
const journeyRequestSectionContent = '[data-test-id="journey-request-section-content"]';
const journeyRequestTitle = '[data-test-id="journey-request-title"]';
const journeyRequestDisplayId = '[data-test-id="journey-request-display-id"]';
const journeyRequestInitiatorName = '[data-test-id="initiator-name"]';
const journeyRequestInitiatedOnValue = '[data-test-id="initiated-on-value"]';
const journeyRequestRedirectBtn = '[data-test-id="journey-request-redirect-btn"]';
const approvalEntity = '[data-test-id="approval-entity"]';
const activityDetailsSliderLarge = '.activity-details-slider-large';

export default create({
  isActivityModalVisible: isVisible(activityModal),
  activityModalHeading: text(activityModalHeader),
  isActivityActionsMenuBtnVisible: isVisible(activityActionsMenuBtn),
  clickActivityActionsBtn: clickable(activityActionsMenuBtn),
  isSendReminderMenuIconVisible: isVisible(sendReminderMenuIcon),
  sendReminderLabel: text(sendReminderLabel),
  isSkipActivityIconVisible: isVisible(skipActivityIcon),
  skipActivityLabel: text(skipActivityLabel),
  isSendReminderMenuItemDisabled: attribute('disabled', sendReminderMenuItem),
  isSkipActivityMenuItemDisabled: attribute('disabled', skipActivityMenuItem),
  clickSendReminderMenuItem: clickable(sendReminderMenuItem),
  clickSkipActivityMenuItem: clickable(skipActivityMenuItem),
  isReminderSentMenuIconVisible: isVisible(reminderSentMenuIcon),
  isSendReminderBtnVisible: isVisible(sendReminderBtn),
  isSendReminderBtnDisabled: attribute('disabled', sendReminderBtn),
  clickSendReminderBtn: clickable(sendReminderBtn),
  isSendReminderBtnIconVisible: isVisible(sendReminderBtnIcon),
  isReminderSentBtnIconVisible: isVisible(reminderSentBtnIcon),
  detailsSectionHeading: text(detailsSectionHeading),
  journeyDataSectionHeading: text(journeyDataSectionHeading),
  isJourneyDataSectionVisible: isVisible(journeyDataSectionHeading),
  triggersAndConditionsSectionHeading: text(triggersAndConditionsSectionHeading),
  isTriggersAndConditionsSectionVisible: isVisible(triggersAndConditionsSectionHeading),
  clickTriggersSection: clickable(triggersAndConditionsSectionHeading),
  isModalFooterVisible: isVisible(modalFooter),
  isModalCancelBtnVisible: isVisible(modalCancelButton),
  accordionTriggers: collection(accordionTrigger, {
    isExpanded: attribute('aria-expanded')
  }),
  isBackButtonVisible: isVisible(backButton),
  clickBackButton: clickable(backButton),
  isJourneyRequestSectionHeadingVisible: isVisible(journeyRequestSectionHeading),
  journeyRequestSectionHeadingText: text(journeyRequestSectionHeading),
  isJourneyRequestSectionContentVisible: isVisible(journeyRequestSectionContent),
  journeyRequestTitleText: text(journeyRequestTitle),
  journeyRequestDisplayIdText: text(journeyRequestDisplayId),
  journeyRequestInitiatorNameText: text(journeyRequestInitiatorName),
  journeyRequestInitiatedOnText: text(journeyRequestInitiatedOnValue),
  isJourneyRequestRedirectBtnVisible: isVisible(journeyRequestRedirectBtn),
  clickJourneyRequestRedirectBtn: clickable(journeyRequestRedirectBtn),
  isApprovalEntityVisible: isVisible(approvalEntity),
  isActivityDetailsSliderLarge: isVisible(activityDetailsSliderLarge)
});

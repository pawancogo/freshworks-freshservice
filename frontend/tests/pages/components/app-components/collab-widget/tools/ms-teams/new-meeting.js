import {
	create,
	isVisible,
	clickable,
  fillable,
  attribute,
  collection,
	value
} from 'ember-cli-page-object';

const meetingVersionUpgrade = '[data-test-id="new-meeting-version-upgrade"]';
const newMeetingForm = '[data-test-id="meeting-collab"]';
const ongoingMeetingWarning = '[data-test-id="ongoing-meeting-warning"]';
const subjectInput = '[formserv-field-name="subject"] input';
const submitButton = '.submit-button button';
const unVerifiedEmailToaster = '.flash-failed-emails';
const viewFailedEmailsBtn = '.flash-failed-emails .hyperlink-btn';
const teamUserSelector =  '[data-test-id="slack-user-dropdown"] .ember-basic-dropdown';
const agentGroupSelector =  '[data-test-id="agent-group-dropdown"] .ember-basic-dropdown';
const unVerifiedEmailSlider =  '.new-channel-failed-user-slider';
const unVerifiedUserEmail = '[data-test-id="unverified-user-email"]';
const userMaxError = '.user-max-error';

export default create({
  newMeetingVersionUpgrade: isVisible(meetingVersionUpgrade),
  showNewMeetingForm: isVisible(newMeetingForm),
  ongoingMeetingWarning: isVisible(ongoingMeetingWarning),
  subjectNameFill: fillable(subjectInput),
  subjectNameValue: value(subjectInput),
  submitButtonClick: clickable(submitButton),
  submitButtonDisabled: attribute('disabled', submitButton),
  unVerifiedEmailToaster: unVerifiedEmailToaster,
  isUnVerifiedEmailToasterVisible: isVisible(unVerifiedEmailToaster),
  clickViewFailedEmails: clickable(viewFailedEmailsBtn),
  isUnVerifiedEmailSliderVisible: isVisible(unVerifiedEmailSlider),
  teamUserSelector,
  agentGroupSelector,
  unVerifiedUserEmails: collection(unVerifiedUserEmail),
  isUserMaxErrorVisible: isVisible(userMaxError)
})

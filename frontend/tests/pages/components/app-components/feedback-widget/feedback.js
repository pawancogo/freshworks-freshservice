import { create, text, clickable, fillable, attribute } from 'ember-cli-page-object';


const PAGE_SELECTORS = {
  title: '[data-test-id="feedback-title"]',
  header: '[data-test-id="feedback-header"]',
  submit: '[data-test-id="feedback-submit-btn"]',
  cancel: '[data-test-id="feedback-cancel-btn"]',
  close: '.close-feedback',
  message: '.feedback-msg-box textarea',
  successMessage: '[data-test-id="success-message"]',
  feedbackWrapper: '.feedback-widget-wrap'
}

const feedbackWidget = create({
  titleContent: text(PAGE_SELECTORS.title),
  headerContent: text(PAGE_SELECTORS.header),
  clickSubmitBtn: clickable(PAGE_SELECTORS.submit),
  clickCancelBtn: clickable(PAGE_SELECTORS.cancel),
  clickCloseBtn: clickable(PAGE_SELECTORS.close),
  fillMessage: fillable(PAGE_SELECTORS.message),
  successMessage: text(PAGE_SELECTORS.successMessage),
  topPositionFeedbackWidget: attribute('style', PAGE_SELECTORS.feedbackWrapper),
  disabledSubmitBtn: attribute('disabled', PAGE_SELECTORS.submit)
});

export default feedbackWidget;
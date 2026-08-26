import { clickable, create, isVisible, text, attribute } from 'ember-cli-page-object';

export default create({
    generateResponseButtonExists: isVisible('[data-test-id=generate-response-btn]'),
    generateResponseErrorText: text('[data-test-id=generate-response-error]'),
    generateResponse: clickable('[data-test-id=generate-response-btn]'),
    generateResponseErrorBanner: isVisible('[data-test-id=generate-response-error-banner]'),
    generateResponseErrorExit: clickable('.alert-content .close-btn'),
    refineErrorBannerExists: isVisible('[data-test-id=refine-error-banner]'),
		refineErrorText: text('[data-test-id="refine-error-banner"] .alert-content > div'),
    generateResponseButtonIsDisabled: {
        scope: '[data-test-id="generate-response-btn"]',
        isDisabled: attribute('disabled')
    },
		feedbackBtnIsVisible: isVisible('.tkt-feedback-btns'),
		clickUpvote: clickable('[data-test-id="fs-feedback-upvote"]'),
		clickDownvote: clickable('[data-test-id="fs-feedback-downvote"]'),
		clickOutside: clickable('.freddy-editor-copilot'),
		clickFeedbackOption: clickable('[data-test-field-name]:first-of-type input[type="checkbox"]'),
		clickFeedbackSubmit: clickable('[data-test-id="submit-button"]'),
		isThankYouBannerVisible: isVisible('[data-test-id="thankyou-message-banner"]'),
		isPopoverVisible: isVisible('.downvote-reasons-popover')
})

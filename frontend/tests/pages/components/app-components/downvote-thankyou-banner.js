import { create, isVisible } from "ember-cli-page-object";

export default create({
  feedbackMessageBannerContainer: {
    scope: '[data-test-id="thankyou-message-banner"]',
    isVisible: isVisible(),
  },
});
import { create, isVisible, triggerable, text, hasClass, clickable, is } from "ember-cli-page-object";

export default create({
  upvoteButton: {
    scope: '[data-test-id="fs-feedback-upvote"]',
    hover: () => {
      const element = document.querySelector('[data-test-id="fs-feedback-upvote-wrapper"]');
      const event = new MouseEvent('mouseenter', { bubbles: true, cancelable: true });
      element.dispatchEvent(event);
    },
    isVisible: isVisible(),
    click: clickable(),
    isDisabled: is(':disabled')
  },
  downvoteButton: {
    scope: '[data-test-id="fs-feedback-downvote"]',
    hover: () => {
      const element = document.querySelector('[data-test-id="fs-feedback-downvote-wrapper"]');
      const event = new MouseEvent('mouseenter', { bubbles: true, cancelable: true });
      element.dispatchEvent(event);
    },
    isVisible: isVisible(),
    click: clickable(),
    isDisabled: is(':disabled')
  },
  status: {
    upvoted: hasClass('upvoted', '.fs-feedback-buttons'),
    downvoted: hasClass('downvoted', '.fs-feedback-buttons')
  }
});

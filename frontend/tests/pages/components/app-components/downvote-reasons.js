import { create, isVisible, triggerable, text, fillable, clickable, is, attribute } from "ember-cli-page-object";

export default create({
  popoverContainerWrapper : {
    scope: '[data-test-id="downvote-reasons-wrapper"]',
    hover: triggerable('mouseenter'),
  },
  popoverContainer: {
    scope: '.downvote-reasons-popover',
    isVisible: isVisible(),
    hidden: attribute('style'),
  },
  popoverCrossBtn: {
    scope: '.downvote-popover-close',
    click: clickable(),
  },
  title: {
    scope: '[data-test-id="popover-header"]',
    text: text()
  },
  reasons: {
    scope: '[data-test-id="feedback-reasons"]',
    poorlyFormatted: {
      scope: '[data-test-field-name="poorly_formatted"]',
      text: text(),
      checkBox: {
        scope: 'input',
        click: clickable(),
      } 
    },
    notRelevant: {
      scope: '[data-test-field-name="not_relevant"]',
      text: text(),
      checkBox: {
        scope: 'input',
        click: clickable(),
      }
    },
    notFactuallyCorrect: {
      scope: '[data-test-field-name="not_factually_correct"]',
      text: text(),
      checkBox: {
        scope: 'input',
        click: clickable(),
      }
    },
    lacksEmpathy: {
      scope: '[data-test-field-name="lacks_empathy"]',
      text: text()
    },
    reasonNotListed: {
      scope: '[data-test-field-name="reason_not_listed"]',
      text: text(),
      checkBox: {
        scope: 'input',
        click: clickable(),
      }
    },
    tooLong: {
      scope: '[data-test-field-name="too_long"]',
      text: text()
    },
    tooShort: {
      scope: '[data-test-field-name="too_short"]',
      text: text()
    }

  },
  textAreaField: {
    scope: '.reason-not-listed-field',
    isVisible: isVisible(),
    fillIn: fillable()
  },
  submitButton: {
    scope: '.downvote-reasons-popover [data-test-id="submit-button"]',
    isVisible: isVisible(),
    isDisabled: is(':disabled'),
    click: clickable()
  }
});
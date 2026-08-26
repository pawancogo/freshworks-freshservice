import { hbs } from 'ember-cli-htmlbars'; 
import { action } from '@storybook/addon-actions'; 

export default {
  title: 'app-components/feedback-widget',
  component: 'AppComponentsFeedbackWidget',
  parameters: {
    docs: {
      description: {
        component: "The FeedbackWidget component is designed to capture user feedback. It provides a customizable interface with options for setting the position, header title, description, and feedback submission actions. The component also handles the display of success messages upon feedback submission."
      }
    },
  }
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
        {{#if this.translationsLoaded }}
          <AppComponents::FeedbackWidget
            @right={{this.right}}
            @top={{this.top}}
            @headerTitle={{this.headerTitle}}
            @headerDescription={{this.headerDescription}}
            @feedbackSentSuccessMsg={{this.feedbackSentSuccessMsg}}
            @submitBtnText={{this.submitBtnText}}
            @feedbackSubmitted={{this.feedbackSubmitted}}
            @msgMinLength={{this.msgMinLength}}
            @submitFeedbackAction={{this.submitFeedbackAction}}
            @feedbackWidgetCloseAction={{this.feedbackWidgetCloseAction}}
            @textareaPlaceholder={{this.textareaPlaceholder}}
          />
        {{/if}}
      `,

      context: {
        ...args,
        loadTranslations: loadTranslations(),
      },
    };
  },

  name: 'Default',

  argTypes: {
    right: {
      type: 'number',
      description: 'The right position of the feedback widget in pixels.',
    },
    top: {
      type: 'number',
      description: 'The top position of the feedback widget in pixels.',
    },
    headerTitle: {
      type: 'string',
      description: 'The title displayed in the feedback widget header.',
    },
    headerDescription: {
      type: 'string',
      description: 'The description displayed in the feedback widget header.',
    },
    feedbackSentSuccessMsg: {
      type: 'string',
      description: 'The success message displayed after feedback is submitted.',
    },
    submitBtnText: {
      type: 'string',
      description: 'The text displayed on the submit button.',
    },
    feedbackSubmitted: {
      type: 'boolean',
      description: 'Indicates whether the feedback has been submitted.',
    },
    msgMinLength: {
      type: 'number',
      description: 'The minimum length required for the feedback message.',
    },
    submitFeedbackAction: {
      type: 'function',
      description: 'The action triggered when the feedback is submitted.',
    },
    feedbackWidgetCloseAction: {
      type: 'function',
      description: 'The action triggered when the feedback widget is closed.',
    },
    textareaPlaceholder: {
      type: 'string',
      description: 'The placeholder text for the feedback message textarea.',
    }
  },

  args: {
    right: 0,
    top: 0,
    headerTitle: 'Feedback',
    headerDescription: 'We value your feedback',
    feedbackSentSuccessMsg: 'Thank you for your feedback!',
    submitBtnText: 'Submit',
    feedbackSubmitted: false,
    msgMinLength: 1,
    submitFeedbackAction: () => action('Feedback submitted')(),
    feedbackWidgetCloseAction: () => action('Feedback widget closed')(),
    textareaPlaceholder: 'Enter your feedback here...'
  },
};
import { hbs } from 'ember-cli-htmlbars';
import { action } from '@storybook/addon-actions';

export default {
  title: 'Components/DownvoteReasons',
  component: 'AppComponentsDownvoteReasonsComponent',
  parameters: {
    docs: {
      description: {
        component: "The `DownvoteReasons` component displays a popover content with selectable reasons for downvoting."
      }
    },
  },
  argTypes: {
    feedbackType: { 
      control: 'text',
      description: 'The type of feedback to determine available downvote reasons'
    },
    submittedReason: { 
      action: 'submitted',
      description: 'Callback function called when reasons are submitted'
    },
    onPopoverClose: { 
      action: 'popover-closed',
      description: 'Callback function called when popover close button is clicked'
    },
    showCloseButton: {
      control: 'boolean',
      description: 'Whether to show the close button in the popover header'
    },
  },
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
        <AppComponents::DownvoteReasons 
          @feedbackType={{this.feedbackType}} 
          @submittedReason={{this.submittedReason}} 
          @onPopoverClose={{this.onPopoverClose}}
          @showCloseButton={{this.showCloseButton}}
        />
      `,
      context: {
        ...args,
        loadTranslations: loadTranslations()
      }
    };
  },

  args: {
    feedbackType: 'reply_generator_feedback',
    showCloseButton: true,
    submittedReason: action('Reasons submitted'),
    onPopoverClose: action('Popover close requested'),
  },
};
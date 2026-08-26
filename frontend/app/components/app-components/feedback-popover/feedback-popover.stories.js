import { hbs } from 'ember-cli-htmlbars';

export default {
  title: 'app-components/feedback-popover',
  component: 'AppComponentsFeedbackPopoverComponent',
  parameters: {
    docs: {
      description: {
        component: "The `FeedbackPopover` component displays a feedback popover with accuracy voting and downvote reasons."
      }
    },
  },
  argTypes: {
    description: { 
      control: 'text',
      description: 'Description text displayed in the feedback header'
    },
    featureType: { 
      control: 'number',
      description: 'The feature type for feedback categorization'
    },
    contextId: { 
      control: 'text',
      description: 'Context ID for the feedback'
    },
    parentContextId: { 
      control: 'text',
      description: 'Parent context ID for the feedback'
    },
    context: { 
      control: 'text',
      description: 'Module (eg: Ticket)'
    },
    onFeedbackSubmitted: { 
      action: 'feedback-submitted',
      description: 'Callback function called when feedback is submitted'
    },
  },
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
        <button>Open Feedback Popover</button>
        <AppComponents::FeedbackPopover 
          @featureType={{this.featureType}}
          @description={{this.description}} 
          @contextId={{this.contextId}}
          @parentContextId={{this.parentContextId}}
          @context={{this.context}}
        />
      `,
      context: {
        ...args,
        loadTranslations: loadTranslations()
      }
    };
  },

  args: {
    description: 'This is a sample feedback description for testing the popover component.',
    featureType: 1,
    contextId: '3',
    parentContextId: '123',
    context: 'ticket',
  },
};

import { hbs } from 'ember-cli-htmlbars';
import { action } from '@storybook/addon-actions';

export default {
  title: 'app-components/feedback-buttons',
  component: 'AppComponentsFeedbackButtons',
  parameters: {
    docs: {
      description: {
        component: "The `FeedbackButtons` component allows users to upvote or downvote content. It features dynamic tooltips and provides feedback using visual icons for positive and negative sentiment.It includes a popover for downvote reasons and a thank-you banner."
      }
    },
  },
};

export const Default = {
  render: (args) => {
    return {
      template: hbs`
        <AppComponents::FeedbackButtons
          @entityId={{this.entityId}}
          @parentEntityId={{this.parentEntityId}}
          @onDownvote={{this.onDownvote}}
          @feedbackType={{this.feedbackType}}
          @canShowFeedbackThankyouBanner={{this.canShowFeedbackThankyouBanner}}
          @thumbsUpTooltipText={{this.thumbsUpTooltipText}}
          @thumbsDownTooltipTex={{this.thumbsDownTooltipTex}}
        />
      `,
      context: {
        entityId: args.entityId,
        parentEntityId: args.parentEntityId,
        onDownvote: action('Downvote action triggered'),
        feedbackType: args.feedbackType,
        canShowFeedbackThankyouBanner: args.canShowFeedbackThankyouBanner,
        thumbsUpTooltipText: args.thumbsUpTooltipText,
        thumbsDownTooltipTex:args.thumbsDownTooltipTex,
      }
    };
  },

  name: 'Default (Unvoted)',

  argTypes: {
    entityId: {
      type: 'number',
      description: 'The ID of the entity being voted on.',
    },
    parentEntityId: {
      type: 'number',
      description: 'The ID of the parent entity, if applicable.',
    },
    onDownvote: {
      type: 'function',
      description: 'The action triggered when the downvote button is clicked.',
    },
    feedbackType: {
      type: 'string',
      description: 'The type of feedback, used to determine popover visibility.',
      control: { type: 'text' },
      options: ['similar-tickets-suggestions', 'other'],
    },
    canShowFeedbackThankyouBanner: {
      type: 'boolean',
      description: 'Controls visibility of the thank-you banner after feedback submission.',
      control: { type: 'boolean' },
    },
    thumbsUpTooltipText: {
      type: 'string',
      description: 'Custom tooltip text for the upvote button (overrides default tooltip).',
      control: { type: 'text' },
    },
    
    thumbsDownTooltipTex: {
      type: 'string',
      description: 'Custom tooltip text for the downvote button (overrides default tooltip).',
      control: { type: 'text' },
    },
  },

  args: {
    entityId: 123,
    parentEntityId: 456,
    onDownvote: action('Downvote action triggered'),
    feedbackType: 'default',
    canShowFeedbackThankyouBanner: false,
    thumbsUpTooltipText: '',
    thumbsDownTooltipTex: '',
  },
};

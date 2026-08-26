import { hbs } from 'ember-cli-htmlbars';

import { action } from '@storybook/addon-actions';
import { set } from '@ember/object';

export default {
  title: 'app-components/attachment-carousel',
  component: 'AppComponentsAttachmentCarousel',
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
            <button type='button' class='btn btn-primary' {{on 'click' (fn (mut showModal))}}>Attachments</button>
            {{#if showModal}}
                <AppComponents::AttachmentCarousel
                    @showModal={{showModal}}
                    @attachments={{attachments}}
                    @currentAttachmentIndex={{currentAttachmentIndex}}
                    @closeModal={{fn closeModal this}}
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

  // based on number of attachments
  argTypes: {
    showModal: {
      description: 'To show/hide the modal',

      type: 'boolean',
    },

    attachments: {
      description: 'Array of attachments',
    },

    currentAttachmentIndex: {
      description: 'Index of current attachment displayed',

      type: 'select',

      options: [0, 1],
    },

    closeModal: {
      description: 'Callback function to close the modal',
    },
  },

  args: {
    showModal: false,

    attachments: [
      {
        created_at: '2023-01-13T13:04:01+05:30',
        updated_at: '2023-01-13T13:04:18+05:30',
        name: 'Price.png',
        attachmentUrl:
          'https://website-assets-fw.freshworks.com/attachments/cksegthxt1evgprg0agwz8g3j-icon-choose-price.full.png',
        content_type: 'image/png',
        size: 468795,
        attachable_type: 'Helpdesk::Note',
      },
      {
        created_at: '2023-01-13T13:04:01+05:30',
        updated_at: '2023-01-13T13:04:18+05:30',
        name: 'Fast.png',
        attachmentUrl:
          'https://website-assets-fw.freshworks.com/attachments/cksfx0eo5021vibg0n897i2jy-80-80.full.png',
        content_type: 'image/png',
        size: 468795,
        attachable_type: 'Helpdesk::Note',
      },
    ],

    currentAttachmentIndex: 0,

    closeModal: function (context) {
      action('Close button was clicked')();
      set(context, 'showModal', false);
    },
  },
};

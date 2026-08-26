import { hbs } from 'ember-cli-htmlbars';

import { action } from '@storybook/addon-actions';

export default {
  title: 'ui-components/ui-copy-button',
  component: 'UiComponentsUiCopyButton',
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
            {{#if this.translationsLoaded}}
              <div class='flex flex-center' style='height:200px'>
                  <UiComponents::UiCopyButton
                    @clipboardText={{clipboardText}}
                    @type={{type}}
                    @showText={{showText}}
                    @textPath={{textPath}}
                    @onCopy={{onCopy}} />
              </div>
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
    clipboardText: {
      description: 'Text to copy',

      type: 'string',
    },

    toolTipPosition: {
      description: 'Position of tooltip. Defaults to `bottom`',

      type: 'select',

      options: [
        'top',
        'right',
        'bottom',
        'left',
        'top-left',
        'top-right',
        'bottom-left',
        'bottom-right',
      ],
    },

    textPath: {
      description:
        'Hint translation text. Defaults to `fs.common.copy(Copy)`',

      type: 'string',
    },

    showText: {
      description:
        'Show the text defined in textPath next to icon. Defaults to `false`',

      type: 'boolean',
    },

    onCopy: {
      description: 'Callback function for copy button click',
    },

    type: {
      description: 'Type of the button. Defaults to `button`',

      type: 'select',

      options: ['button', 'link'],
    },
  },

  args: {
    clipboardText: 'text to copy',
    toolTipPosition: 'bottom',
    textPath: 'fs.common.copy_url',
    showText: false,

    onCopy: function () {
      action('Copy button was clicked')();
    },

    type: 'button',
  },
};

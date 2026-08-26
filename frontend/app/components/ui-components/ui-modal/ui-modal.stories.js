import { hbs } from 'ember-cli-htmlbars';

import { action } from '@storybook/addon-actions';

export default {
  title: 'ui-components/ui-modal',
  component: 'UiComponentsUiModal',
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
                <button type='button'
                    class = 'btn'
                    data-test-id = 'po-ati-btn'
                    role = 'button'
                    {{on 'click' (fn (mut this.toggleModal))}}>
                    Open modal
                </button>
                {{#if this.toggleModal}}
                    <UiComponents::UiModal 
                        @toggleModal = {{this.toggleModal}}
                        @modalTitle = {{this.modalTitle}}
                        @submitText = {{this.submitText}}
                        @submitAction = {{this.btnAction}}
                        @confirmModal = {{this.confirmModal}}
                        @defaultModal = {{this.defaultModal}}
                        @cancelText = {{this.cancelText}}
                        @closeOnOutsideClick = {{this.closeOnOutsideClick}}
                        @sideModalDirection= {{this.sideModalDirection}}
                    />
                {{/if}}
            `,

      context: {
        ...args,
        btnAction: () => action('Submit button was clicked')(),
        loadTranslation: loadTranslations(),
      },
    };
  },

  name: 'Default',

  argTypes: {
    closeOnOutsideClick: {
      description:
        'Specifies whether to close the modal if the user clicks outside',

      type: 'boolean',
    },

    modalClassBindings: {
      description: 'Additional class bindings for the modal',

      type: 'string',
    },

    modalTitle: {
      description: 'The title for the modal',

      type: 'string',
    },

    defaultModal: {
      description: 'To show default modal or not',

      type: 'boolean',
    },

    confirmModal: {
      description: 'To show confirm modal or not',

      type: 'boolean',
    },

    sideModalDirection: {
      description: 'The direction from where the modal is to be opened',
      options: ['', 'left', 'right'],

      control: {
        type: 'select',

        labels: {
          left: 'left',
          right: 'right',
        },
      },
    },

    cancelText: {
      description:
        'The text to be displayed on bottom left side button in the modal',

      type: 'string',
    },

    submitText: {
      description:
        'The text to be displayed on bottom right side button in the modal',

      type: 'string',
    },
  },

  args: {
    closeOnOutsideClick: false,
    modalClassBindings: '',
    modalTitle: 'Modal Title',
    defaultModal: true,
    confirmModal: false,
    sideModalDirection: 'right',
    cancelText: 'Cancel',
    submitText: 'Submit',
  },
};

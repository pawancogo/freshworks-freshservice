import { hbs } from 'ember-cli-htmlbars';
import { action } from '@storybook/addon-actions';

export default {
  title: 'ui-components/alerts',
  component: 'UiComponentsAlerts',
  parameters: {
    docs: {
      description: {
        component: "The UiComponents::Alerts component is used to display alert banners with customizable types, icons, and close functionality. It supports different alert types such as warning, error, and success, and can be configured to be removable or not."
      }
    },
  }
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
        {{#if this.translationsLoaded}}
          <UiComponents::Alerts
            @class={{this.class}}
            @type={{this.type}}
            @onClose={{this.onClose}}
            @removable={{this.removable}}
            @isOpen={{this.isOpen}}
            @icon={{this.icon}}
          >
          This is a sample alert message to demonstrate how the alert component works. It provides important information to the user and can be customized to display different types of alerts such as success, error, warning, and info. Make sure to use this component to notify users about important updates or actions they need to take.
          </UiComponents::Alerts>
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
    class: {
      type: 'string',
      description: 'Custom CSS class for the alert component',
    },
    type: {
      type: 'string',
      description: 'Type of alert (e.g., warning, error, success)',
      options: ['warning', 'error', 'success', 'info'],
      control: { type: 'select' }
    },
    onClose: {
      type: 'function',
      description: 'Callback function triggered when the alert is closed',
    },
    removable: {
      type: 'boolean',
      description: 'Determines if the alert can be removed',
    },
    isOpen: {
      type: 'boolean',
      description: 'Controls the visibility of the alert',
    },
    icon: {
      type: 'string',
      description: 'Icon to be displayed in the alert',
    }
  },

  args: {
    class: 'custom-class',
    type: 'error',
    onClose: () => action('Alert closed')(),
    removable: true,
    isOpen: true,
    icon: 'alert-orange'
  },
};
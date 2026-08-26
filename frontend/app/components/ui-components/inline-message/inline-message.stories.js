import { hbs } from 'ember-cli-htmlbars';

export default {
  title: 'ui-components/inline-message',
  component: 'UiComponentsInlineMessage',
  parameters: {
    docs: {
      description: {
        component: "The Inline Message component is used to display brief messages with different types such as info, error, and warning. It supports custom icons and CSS classes for styling."
      }
    },
  }
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
        {{#if this.translationsLoaded }}
          <UiComponents::InlineMessage
            @type={{this.type}}
            @icon={{this.icon}}
            @cssClass={{this.cssClass}}
            @iconClass={{this.iconClass}}
          >
            Sample message content goes here.
          </UiComponents::InlineMessage>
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
    type: {
      type: 'select',
      options: ['', 'info', 'error', 'warning'],
      description: 'The type of the message which determines the icon and styling.'
    },
    icon: {
      type: 'string',
      description: 'Custom icon to be used for the message. Overrides the default icon based on type.'
    },
    cssClass: {
      type: 'string',
      description: 'Additional CSS classes for custom styling of the message.'
    },
    iconClass: {
      type: 'string',
      description: 'CSS class for the icon. Can be used to apply custom styles to the icon.'
    },
  },

  args: {
    type: 'info',
    icon: '',
    cssClass: '',
    iconClass: ''
  },
};
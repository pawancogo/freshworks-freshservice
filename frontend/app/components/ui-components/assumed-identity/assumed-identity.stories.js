import { hbs } from 'ember-cli-htmlbars';

export default {
  title: 'ui-components/assumed-identity',
  component: 'UiComponentsAssumedIdentity',
  parameters: {
    docs: {
      description: {
        component: "The Assumed Identity component displays a page error with a message and a link to revert identity when the user is assumed. It uses the PageError component to show an error image, title, and description."
      }
    },
  }
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
        {{#if this.translationsLoaded}}
          <UiComponents::AssumedIdentity />
        {{/if}}
      `,

      context: {
        ...args,
        loadTranslations: loadTranslations()
      },
    };
  },

  name: 'Default',

  argTypes: {},

  args: {},
};
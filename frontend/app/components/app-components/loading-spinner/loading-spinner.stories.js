import { hbs } from 'ember-cli-htmlbars';

export default {
  title: 'app-components/loading-spinner',
  component: 'AppComponentsLoadingSpinner',
  parameters: {
    docs: {
      description: {
        component: "The LoadingSpinner component is used to display a loading indicator with a spinner and optional text. It is typically used to indicate that a process is ongoing and the user should wait for it to complete."
      }
    },
  }
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
        {{#if this.translationsLoaded }}
          <AppComponents::LoadingSpinner
            @content={{this.content}}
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
    content: {
      type: 'string',
      description: 'Optional text to display alongside the loading spinner. Defaults to a localized loading placeholder text if not provided.',
    }
  },

  args: {
    content: 'Loading, please wait...',
  },
};
import { hbs } from 'ember-cli-htmlbars';

export default {
  title: 'ui-components/code-snippet',
  component: 'UiComponentsCodeSnippet',
  parameters: {
    docs: {
      description: {
        component: "This component will render a code snippet container with the functionality of copying the code. It takes two arguments: a code snippet as a string and the title of the container."
      }
    },
  }
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
      {{#if this.translationsLoaded }}
        <UiComponents::CodeSnippet
          @snippet={{this.snippet}}
          @titleKey={{this.titleKey}}
        />
      {{/if}}
      `,
      context: {
        ...args,
        loadTranslations: loadTranslations()
      },
    };
  },

  name: 'Default',

  argTypes: {
    snippet: {
      type: 'string',
      description: 'The code snippet to be displayed and copied.',
    },
    titleKey: {
      type: 'string',
      description: 'The translation key for the title of the code snippet container.',
    }
  },

  args: {
    snippet: 'console.log("Hello, World!");',
    titleKey: 'fs.common.code_snippet'
  },
};
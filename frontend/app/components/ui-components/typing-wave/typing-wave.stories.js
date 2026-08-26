import { hbs } from 'ember-cli-htmlbars';

export default {
  title: 'ui-components/typing-wave',
  component: 'UiComponentsTypingWave',
  parameters: {
    docs: {
      description: {
        component: "The TypingWave component is a visual indicator used to show a typing animation, typically used to indicate that someone is typing a message. It consists of three animated dots."
      }
    },
  }
};

export const Default = {
  render: (args) => {
    return {
      template: hbs`
        <UiComponents::TypingWave />
      `,
      context: {
        ...args,
      },
    };
  },

  name: 'Default',

  argTypes: {
    // No arguments are defined in the component or template files
  },

  args: {
    // No arguments to pass
  },
};
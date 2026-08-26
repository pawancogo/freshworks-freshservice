import { hbs } from 'ember-cli-htmlbars'; 
import { action } from '@storybook/addon-actions'; 

export default {
  title: 'ui-components/ui-toggle-switch',
  component: 'UiComponentsUiToggleSwitch',
  parameters: {
    docs: {
      description: {
        component: "The UiToggleSwitch component is a customizable toggle switch used to represent a boolean state. It supports various properties such as value, disabled state, and custom classes, and provides callback actions for change events."
      }
    },
  }
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
        {{#if this.translationsLoaded }}
          <UiComponents::UiToggleSwitch
            @class={{this.class}}
            @value={{this.value}}
            @onchange={{this.onchange}}
            @dataTestId={{this.dataTestId}}
            @disabled={{this.disabled}}
            @id={{this.id}}
            @label={{this.label}}
            @valuePath={{this.valuePath}}
            @checkboxClass={{this.checkboxClass}}
            @hintText={{this.hintText}}
            @testId={{this.testId}}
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
    class: {
      type: 'string',
      description: 'Custom CSS class for the toggle switch container.',
    },
    value: {
      type: 'boolean',
      description: 'The current value of the toggle switch.',
    },
    onchange: {
      type: 'function',
      description: 'Callback function triggered when the toggle switch value changes.',
    },
    dataTestId: {
      type: 'string',
      description: 'Data test ID for the toggle switch.',
    },
    disabled: {
      type: 'boolean',
      description: 'Disables the toggle switch if set to true.',
    },
    id: {
      type: 'string',
      description: 'ID for the toggle switch element.',
    },
    label: {
      type: 'string',
      description: 'Aria label for the toggle switch.',
    },
    valuePath: {
      type: 'string',
      description: 'Name attribute for the input element.',
    },
    checkboxClass: {
      type: 'string',
      description: 'Custom CSS class for the checkbox input.',
    },
    hintText: {
      type: 'string',
      description: 'Hint text for the toggle switch.',
    },
    testId: {
      type: 'string',
      description: 'Test ID for the toggle switch.',
    },
  },

  args: {
    class: 'default-toggle-class',
    value: false,
    onchange: () => action('Toggle switch changed')(),
    dataTestId: 'toggle-switch',
    disabled: false,
    id: 'toggle-switch-id',
    label: 'Toggle Switch',
    valuePath: 'toggle-switch-value',
    checkboxClass: 'checkbox-class',
    hintText: 'Toggle switch hint',
    testId: 'toggle-switch-test-id',
  },
};
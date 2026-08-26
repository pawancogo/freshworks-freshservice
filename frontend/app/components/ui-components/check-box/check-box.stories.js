import { hbs } from 'ember-cli-htmlbars';
import { action } from '@storybook/addon-actions';

export default {
  title: 'ui-components/check-box',
  component: 'UiComponentsCheckBox',
  parameters: {
    docs: {
      description: {
        component: "The CheckBox component is a versatile UI element that allows users to select or deselect options. It supports various states such as checked, unchecked, and indeterminate, and can display labels based on its selection state. The component is customizable with properties for labels, disabled state, and event handling."
      }
    },
  }
};

export const Default = {
  render: (args) => {
    return {
      template: hbs`
        <UiComponents::CheckBox
          @id={{this.id}}
          @value={{this.value}}
          @indeterminate={{this.indeterminate}}
          @disabled={{this.disabled}}
          @showLabelOnSelected={{this.showLabelOnSelected}}
          @showLabelOnUnSelected={{this.showLabelOnUnSelected}}
          @label={{this.label}}
          @classBindings={{this.classBindings}}
          @checkBoxEvent={{this.checkBoxEvent}}
        />
      `,
      context: {
        ...args,
      },
    };
  },

  name: 'Default',

  argTypes: {
    id: {
      type: 'string',
      description: 'The unique identifier for the checkbox input field.',
    },
    value: {
      type: 'boolean',
      description: 'Determines if the checkbox is checked.',
    },
    indeterminate: {
      type: 'boolean',
      description: 'Sets the checkbox to an indeterminate state.',
    },
    disabled: {
      type: 'boolean',
      description: 'Disables the checkbox, preventing user interaction.',
    },
    showLabelOnSelected: {
      type: 'boolean',
      description: 'Shows the label when the checkbox is selected.',
    },
    showLabelOnUnSelected: {
      type: 'boolean',
      description: 'Shows the label when the checkbox is unselected.',
    },
    label: {
      type: 'string',
      description: 'The label text displayed next to the checkbox.',
    },
    classBindings: {
      type: 'string',
      description: 'CSS class bindings for styling the checkbox.',
    },
    checkBoxEvent: {
      type: 'function',
      description: 'Callback function triggered on checkbox state change.',
    },
  },

  args: {
    id: 'ui-component-check-box-input',
    value: false,
    indeterminate: false,
    disabled: false,
    showLabelOnSelected: false,
    showLabelOnUnSelected: true,
    label: 'Select All',
    classBindings: '',
    checkBoxEvent: () => action('Checkbox state changed')(),
  },
};
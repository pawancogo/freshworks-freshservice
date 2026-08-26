import { hbs } from 'ember-cli-htmlbars';
import { action } from '@storybook/addon-actions';
import { A } from '@ember/array';

export default {
  title: 'ui-components/button-group-toggler',
  component: 'UiComponentsButtonGroupToggler',
  parameters: {
    docs: {
      description: {
        component: "The Button Group Toggler component is used to render a group of toggle buttons. It allows for toggling between different states or views, controlled by the parent component or internally. It accepts an array of button objects, a default active button ID, and a callback for button toggle events."
      }
    },
  }
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
        {{#if this.translationsLoaded }}
          <UiComponents::ButtonGroupToggler
            @buttonsArray={{this.buttonsArray}}
            @defaultBtnId={{this.defaultBtnId}}
            @onButtonToggle={{this.onButtonToggle}}
            @parentHasButtonToggleControl={{this.parentHasButtonToggleControl}}
            @containerId={{this.containerId}}
            @onFilterTypeButtonsInsert={{this.onFilterTypeButtonsInsert}}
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
    buttonsArray: {
      type: 'array',
      description: 'Array of button objects with id, text, and optional icon properties.',
    },
    defaultBtnId: {
      type: 'string',
      description: 'The ID of the default active button.',
      options: ['basic-filter', 'advanced-filter'],
      control: { type: 'select' }
    },
    onButtonToggle: {
      type: 'function',
      description: 'Callback function triggered when a button is toggled.',
    },
    parentHasButtonToggleControl: {
      type: 'boolean',
      description: 'Determines if the parent component controls the active button.',
    },
    containerId: {
      type: 'string',
      description: 'The ID of the container element.',
    },
    onFilterTypeButtonsInsert: {
      type: 'function',
      description: 'Callback function triggered when the buttons are inserted into the DOM.',
    }
  },

  args: {
    buttonsArray: A([
      { id: 'basic-filter', text: 'Basic Filter' },
      { id: 'advanced-filter', text: 'Advanced Filter' }
    ]),
    defaultBtnId: 'basic-filter',
    onButtonToggle: () => action('Button toggled')(),
    parentHasButtonToggleControl: false,
    containerId: 'basic-advanced-filter-toggler',
    onFilterTypeButtonsInsert: () => action('Buttons inserted')(),
  },
};
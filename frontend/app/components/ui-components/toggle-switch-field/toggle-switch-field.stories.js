import { hbs } from 'ember-cli-htmlbars'; // always required
import { action } from '@storybook/addon-actions'; // only required if any callback function is passed as argument to the component
import EmberObject from '@ember/object'; // only required if any model is passed as argument to the component

export default {
  title: 'ui-components/toggle-switch-field',
  component: 'UiComponentsToggleSwitchField',
  parameters: {
    docs: {
      description: {
        component: "The ToggleSwitchField component is an Ember component that provides a toggle switch UI element. It binds to a model's property and updates it when the switch is toggled. The component can be customized with a schema for additional field options and classes.",
      }
    },
  }
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
        {{#if this.translationsLoaded }}
        <div style="width:30%;border:1px solid black;padding:16px;border-radius:8px">
          <UiComponents::ToggleSwitchField
            @model={{this.model}}
            @propertyName={{this.propertyName}}
            @schema={{this.schema}}
            @onUpdate={{this.onUpdate}}
          />
        </div>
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
    model: {
      type: 'object',
      description: 'The model object that contains the property to be toggled.',
    },
    propertyName: {
      type: 'string',
      description: 'The name of the property on the model that the toggle switch will update.',
    },
    schema: {
      type: 'object',
      description: 'Schema object containing field options and classes for customization.',
    },
    onUpdate: {
      type: 'function',
      description: 'Callback function triggered when the toggle switch is updated.',
    },
  },

  args: {
    model: EmberObject.create(),
    propertyName: 'settings.display_timestamp',
    schema: {
      fieldClasses: 'custom-field-class',
      label: 'Display Timestamp',
      fieldOptions: {
        switchClasses: 'custom-switch-class'
      }
    },
    onUpdate: () => action('Toggle switch updated')(),
  },
};
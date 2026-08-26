import { hbs } from 'ember-cli-htmlbars';
import EmberObject from '@ember/object';
import { on } from "@ember/object/evented";
import { setProperties } from "@ember/object";
import { action } from '@storybook/addon-actions';

export default {
  title: 'ui-components/color-input-field',
  component: 'UiComponents::ColorInputField',
  parameters: {
    docs: {
      description: {
        component: 'The ColorInputField component is designed to provide a user interface for selecting and inputting color values. It integrates a text field and a color picker, allowing users to input color values directly or select them using a color picker. The component updates the model with the selected color value and supports customization through various properties.',
      },
    },
  },
};

const initOnUpdate = () => {
  return on('init', async function () {
    setProperties(this, {
      onUpdate: (model, prop, value) => { 
        action('onUpdate')(model, prop, value);
        setProperties(model,{[prop]:value}) 
      },
    });
  });
};

export const Default = {
  render: (args) => {
    return {
      template: hbs`
      <div class="ember-form">
        <form>
          <div class="form-field">
            <UiComponents::ColorInputField
              @model={{this.model}}
              @propertyName={{this.propertyName}}
              @schema={{this.schema}}
              @formScope={{this.formScope}}
              @onUpdate={{this.onUpdate}}
            />
          </div>
        </form>
      </div>
      `,
      context: {
        ...args,
        initOnUpdate: initOnUpdate(),
      },
    };
  },

  name: 'Default',

  argTypes: {
    model: {
      type: 'object',
      description: 'The model object that holds the color value.',
      control: false
    },
    propertyName: {
      type: 'string',
      description: 'The property name on the model where the color value is stored.',
      control: false
    },
    schema: {
      type: 'object',
      description: 'Schema object containing configuration for the input field, such as label and placeholder.',
    },
    formScope: {
      type: 'string',
      description: 'Scope of the form to which this input field belongs.',
      control: false
    },
    onUpdate: {
      type: 'function',
      description: 'Callback function to be called when the color value is updated.',
    },
  },

  args: {
    model: EmberObject.create({
      color: '#000000'
    }),
    propertyName: 'color',
    schema: {
      label: 'Text Color',
      placeholder: 'Enter color',
      required: true,
      fieldClasses: 'color-input',
    },
    formScope: 'default'
  },
};
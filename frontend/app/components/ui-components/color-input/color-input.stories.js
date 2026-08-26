import { hbs } from 'ember-cli-htmlbars';
import { action } from '@storybook/addon-actions';
import { on } from "@ember/object/evented";
import { setProperties } from "@ember/object";

export default {
  title: 'ui-components/color-input',
  component: 'UiComponentsColorInput',
  parameters: {
    docs: {
      description: {
        component: "The ColorInput component is a customizable color picker input that allows users to select and input color values. It supports transparency detection and updates its value based on user interaction."
      }
    },
  }
};

const initOnChange = () => {
  return on('init', async function () {
    setProperties(this, {
      onChange: (arg) => setProperties(this,{value: arg.currentTarget.value}),
    });
  });
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
        {{#if this.translationsLoaded }}
          <div style="width: 300px;" class="portal-designer">
            <UiComponents::ColorInput
              @value={{this.value}}
              @labelText={{this.labelText}}
              @onInput={{this.onInput}}
              @onChange={{this.onChange}}
              @isSection={{this.isSection}}
            />
          </div>
        {{/if}}
      `,

      context: {
        ...args,
        loadTranslations: loadTranslations(),
        initOnChange: initOnChange()
      },
    };
  },

  name: 'Default',

  argTypes: {
    value: {
      type: 'string',
      description: 'The current color value of the input.',
    },
    labelText: {
      type: 'string',
      description: 'The label text for the color input.',
    },
    onInput: {
      type: 'function',
      description: 'Callback function triggered on input event.',
    },
    onChange: {
      type: 'function',
      description: 'Callback function triggered on change event.',
    },
    isSection: {
      type: 'boolean',
      description: 'Determines if the input is part of a section, affecting its styling.',
    }
  },

  args: {
    value: '#000000',
    labelText: 'Select Color',
    onInput: (newColor) => {
      action('onInput event triggered')(newColor);
    },
    isSection: true
  },
};
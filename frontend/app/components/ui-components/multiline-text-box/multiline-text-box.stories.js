import { hbs } from 'ember-cli-htmlbars';

import { action } from '@storybook/addon-actions';

export default {
  title: 'ui-components/multiline-text-box',
  component: 'UiComponentsMultilineTextBox',
};

export const Default = {
  render: (args) => {
    return {
      template: hbs`
              <div style='width: 300px;'>
                <UiComponents::MultilineTextBox
                  @placeholder = {{this.placeholder}}
                  @label = {{this.label}}
                  @buttonLabel = {{this.buttonLabel}}
                  @searchCallback = {{this.onSubmitCallback}}
                  @clearCallback = {{this.onClearCallback}}
                  @minLength = {{this.minLength}}
                  @maxLength = {{this.maxLength}}
                  @autoFocus = {{this.autoFocus}}
                  @searchOnEnter = {{this.searchOnEnter}}
                  @collapseOnFocusOut = {{this.collapseOnFocusOut}}
                  @debounce = {{this.debounce}}
                  @debounceDelay = {{this.debounceDelay}}
                  @icon = {{this.icon}}
                  @buttonIcon = {{this.buttonIcon}}
                />
              </div>
            `,

      context: {
        ...args,
        onSubmitCallback: () => action('search button clicked')(),
        onClearCallback: () => action('clear button clicked')(),
      },
    };
  },

  name: 'Default',

  argTypes: {
    label: {
      description: 'Label for the input',

      type: 'string',
    },

    buttonLabel: {
      description: 'Name for the search button',

      type: 'string',
    },

    placeholder: {
      description: 'Placeholder for the input',

      type: 'string',
    },

    icon: {
      description:
        'svg file name of the icon which will be displayed on the left to label',

      type: 'string',
    },

    buttonIcon: {
      description:
        'svg file name of the icon which will be displayed on the submit button. If buttonIcon is given buttonLabel will not be displayed',

      type: 'string',
    },

    minLength: {
      description:
        "Minimum characters to be entered to submit and to show submit button. Default value is '1' ",

      type: 'number',

      defaultValue: 1,
    },

    maxLength: {
      description:
        "Maximum characters that can be entered. Default value is '255'",

      type: 'number',

      defaultValue: 255,
    },

    collapseOnFocusOut: {
      description:
        "Shows only the first line if the input is blurred. Defaults to 'true' ",

      type: 'boolean',

      defaultValue: true,
    },

    searchOnEnter: {
      description:
        "Submits input when 'Enter' key is pressed. Defaults to 'true'",

      type: 'boolean',

      defaultValue: true,
    },

    autoFocus: {
      description:
        "auto focus input on page load and re-render. Defaults to 'false'",

      type: 'boolean',

      defaultValue: false,
    },

    debounce: {
      description:
        "If true invokes searchCallback with debounce delay. Submit button will not be displayed when this is true. Defaults to 'false'",

      type: 'boolean',

      defaultValue: false,
    },

    debounceDelay: {
      description: "Delay in ms for debounce search. Defaults to 'false'",

      type: 'number',

      defaultValue: 350,
    },

    searchCallback: {
      description:
        'Callback method to invoke on press Enter or on click of submit button',

      type: 'function',

      control: false,
    },

    clearCallback: {
      description:
        'Callback method to invoke on clear input using the clear button',

      type: 'function',

      control: false,
    },
  },

  args: {
    label: 'Search label goes here',
    buttonLabel: 'Go',
    placeholder: 'Type something and Enter',
  },
};

export const WithIcons = {
  render: (args) => {
    return {
      template: hbs`
              <div style='width: 300px;'>
                <UiComponents::MultilineTextBox
                  @placeholder    = {{this.placeholder}}
                  @label          = {{this.label}}
                  @buttonLabel    = {{this.buttonLabel}}
                  @searchCallback = {{this.onSubmitCallback}}
                  @clearCallback  = {{this.onClearCallback}}
                  @minLength  = {{this.minLength}}
                  @maxLength  = {{this.maxLength}}
                  @autoFocus = {{this.autoFocus}}
                  @searchOnEnter = {{this.searchOnEnter}}
                  @collapseOnFocusOut = {{this.collapseOnFocusOut}}
                  @debounce = {{this.debounce}}
                  @debounceDelay = {{this.debounceDelay}}
                  @icon = {{this.icon}}
                  @buttonIcon = {{this.buttonIcon}}
                />
              </div>
            `,

      context: {
        ...args,
        onSubmitCallback: () => action('search button clicked')(),
        onClearCallback: () => action('clear button clicked')(),
      },
    };
  },

  name: 'With icons',

  args: {
    label: 'Search folder with',
    placeholder: 'Type file name to search',
    icon: 'folder',
    buttonIcon: 'search',
  },
};

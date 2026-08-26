import { hbs } from 'ember-cli-htmlbars';

export default {
  title: 'ui-components/ui-pills',
  component: 'UiComponentsUiPills',
  parameters: {
    docs: {
      description: {
        component: 'Component used to represent labels and tags in rectangular boxes. Multiple pills can collapse into one indicator pill indicating number of pills not shown.'
      }
    },
  }
};

export const Default = {
  render: (args) => {
    return {
      template: hbs`
              <UiComponents::UiPills
                  @hideTooltip={{this.hideTooltip}}
                  @value={{this.value}}
                  @maxDisplayCount={{this.maxDisplayCount}}
                  @column={{this.column}}
              />
            `,

      context: {
        ...args,
      },
    };
  },

  name: 'Default',

  argTypes: {
    hideTooltip: {
      description: 'To show pill tooltip or not',

      type: {
        name: 'boolean',
        required: false,
      },
    },

    value: {
      description: 'Strings representing pill labels',

      type: 'array',
    },

    alternativeMode: {
      description:
        'Warning: Not an component arg, set this to true to see alternative usage.',

      type: 'boolean',

      table: {
        category: 'Display Metadata',
      },
    },

    maxDisplayCount: {
      description: 'Max pills to display, other labels are collapsed',

      type: {
        name: 'number',
        required: false,
      },

      if: {
        arg: 'alternativeMode',
        truthy: false,
      },

      table: {
        category: 'Display Metadata',
      },
    },

    column: {
      description:
        'Column Object representing table column, ' +
        'should contain maxDisplayCount as a property',

      type: 'object',

      if: {
        arg: 'alternativeMode',
      },

      table: {
        category: 'Display Metadata',
      },
    },
  },

  args: {
    hideTooltip: false,
    value: ['API', 'Okta', 'Slack', 'Aliens'],
    maxDisplayCount: 2,

    column: {
      maxDisplayCount: 1,
    },
  },
};

import { hbs } from 'ember-cli-htmlbars';

export default {
  title: 'ui-components/ember-table-wrapper/common-cell-components/size-cell',
  component: 'UiComponents::EmberTableWrapper::CommonCellComponents::SizeCell',
  parameters: {
    docs: {
      description: {
        component: "The SizeCell component is used to display the size of a file in a human-readable format. It takes a value representing the file size and formats it accordingly."
      }
    },
  }
};

export const Default = {
  render: (args) => {
    return {
      template: hbs`
        <UiComponents::EmberTableWrapper::CommonCellComponents::SizeCell
          @value={{this.value}}
        />
      `,
      context: {
        ...args
      },
    };
  },

  name: 'Default',

  argTypes: {
    value: {
      type: 'number',
      description: 'The size of the file to be displayed, in bytes.',
    }
  },

  args: {
    value: 1024
  },
};

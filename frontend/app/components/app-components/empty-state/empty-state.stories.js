import { hbs } from 'ember-cli-htmlbars';

export default {
  title: 'app-components/empty-state',
  component: 'AppComponentsEmptyState',
};

// This story is an exmple for passing asset url as argument
export const Default = {
  render: (args) => {
    return {
      template: hbs`
                <div class='empty-sidemodal-list-content'>
                    <AppComponents::EmptyState
                        @imgUrl = {{this.imgUrl}}
                        @emptyMessage = {{this.emptyMessage}}
                        @hintText = {{this.hintText}}
                    />
                </div>
            `,

      context: {
        ...args,
      },
    };
  },

  name: 'Default',

  argTypes: {
    emptyMessage: {
      description: 'The empty message to be displayed.',

      type: {
        name: 'string',
        required: true,
      },
    },

    imgUrl: {
      description: 'URL of the image to be displayed above the message.',

      type: {
        name: 'string',
        required: true,
      },
    },

    hintText: {
      description: 'The hint text displayed below `emptyMessage`.',

      type: {
        name: 'string',
        required: false,
      },
    },
  },

  args: {
    emptyMessage: 'Sorry, No results found',
    imgUrl: '/a/assets/images/empty-states/no-results.svg',
    hintText: 'Try a different category, maybe?',
  },
};

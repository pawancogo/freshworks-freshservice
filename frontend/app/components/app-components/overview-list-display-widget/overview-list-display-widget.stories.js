import { hbs } from 'ember-cli-htmlbars';

import { action } from '@storybook/addon-actions';

export default {
  title: 'app-components/overview-list-display-widget',
  component: 'AppComponentsOverviewListDisplayWidget',
};

export const Default = {
  render: (args) => {
    return {
      template: hbs`
              <AppComponents::OverviewListDisplayWidget
               	@key={{this.key}}
                @iconKey={{this.iconKey}}
                @customClass={{this.customClass}}
                @isDisabled={{this.isDisabled}}
                @heading={{this.heading}}
                @handleCardTabButtonClicked={{this.handleCardTabButtonClicked}}
                @currentSelected={{this.currentSelected}}
                @carouselSize={{this.carouselSize}}
                @linkText={{this.linkText}}
                @handleFooterButtonClicked={{this.handleFooterButtonClicked}}
                @isLoading={{this.isLoading}}
              >
              	child components
              </AppComponents::OverviewListDisplayWidget>
            `,

      context: {
        ...args,
      },
    };
  },

  name: 'Default',

  argTypes: {
    key: {
      description: 'Key used to give id and used by aria',

      type: 'string',
    },

    iconKey: {
      description: 'Provide a valid svg-jar icon',

      type: 'string',
    },

    customClass: {
      description: 'custom class name for the card container',

      type: 'string',
    },

    heading: {
      description: 'Header of the card',

      type: 'string',
    },

    handleCardTabButtonClicked: {
      description:
        'function callback triggered on clicking the footer tab buttons',

      type: 'callback',
    },

    currentSelected: {
      description: 'current slide selected in the card',

      type: 'number',
    },

    carouselSize: {
      description: 'number of slides in the card',

      type: 'number',
    },

    linkText: {
      description: 'footer text for the footer button',

      type: 'string',
    },

    handleFooterButtonClicked: {
      description: 'footer button callback',

      type: 'callback',
    },

    isLoading: {
      description: 'when true shows a loading indicator in body',

      type: 'boolean',
    },
  },

  args: {
    key: 'software-widget',
    iconKey: 'software',
    customClass: 'my-custom-class',
    heading: 'Discovery',
    handleCardTabButtonClicked: () => action('handleCardTabButtonClicked')(),
    currentSelected: 1,
    carouselSize: 3,
    linkText: 'Click Me',
    handleFooterButtonClicked: () => action('handleFooterButtonClicked')(),
    isLoading: false,
    isDisabled: false,
  },
};

import { hbs } from 'ember-cli-htmlbars';
import { action } from '@storybook/addon-actions';

export default {
	title: 'app-components/Navigation',
	component: 'AppComponentsNavigation',
	parameters: {
		docs: {
			description: {
				component: 'This component is used navigate between module items',
			},
		},
	},
};

export const Default = {
	render: (args, { globals: { loadTranslations } }) => {
		return {
			template: hbs`
        <AppComponents::Navigation
        @prevItemLabel={{this.prevItemLabel}}
        @nextItemLabel={{this.nextItemLabel}}
        @prevItemTooltip={{this.prevItemTooltip}}
        @nextItemTooltip={{this.nextItemTooltip}}
        @delayInitialization={{this.delayInitialization}}
        @model={{this.model}}
        @navigateItem={{this.navigateItem}}
        @getAdjacentItems={{this.getAdjacentItems}}
        />
    `,
			context: {
				...args,
				loadTranslations: loadTranslations(),
			},
		};
	},
  name: "Default",

  argTypes: {
    prevItemLabel: {
      description: "The label for the previous item button.",
      type: { name: "string" },
    },
    nextItemLabel: {
      description: "The label for the next item button.",
      type: { name: "string" },
    },
    prevItemTooltip: {
      description: "The tooltip for the previous item button.",
      type: { name: "string" },
    },
    nextItemTooltip: {
      description: "The tooltip for the next item button.",
      type: { name: "string" },
    },
    delayInitialization: {
      description: "Whether to delay the initialization of the component.",
      type: { name: "boolean" },
    },
    model: {
      description: "The model object containing data for the component.",
      type: { name: "object" },
    },
    navigateItem: {
      description: "Action to navigate to the specified item.",
      action: "navigateItem",
    },
    getAdjacentItems: {
      description: "Action to get adjacent items.",
      action: "getAdjacentItems",
    },
  },

  args: {
    prevItemLabel: 'Previous Item',
    nextItemLabel: 'Next Item',
    prevItemTooltip: 'Go to previous item',
    nextItemTooltip: 'Go to next item',
    delayInitialization: false,
    model: {
      adjacentItems: async () => ({
        previousItem: { id: 1 },
        nextItem: { id: 2 },
      }),
    },
    navigateItem: action('navigateItem'),
    getAdjacentItems: (resp) => ({
      previousItem: resp.previousItem,
      nextItem: resp.nextItem,
    }),
  },
};

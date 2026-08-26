import { hbs } from 'ember-cli-htmlbars';

export default {
	title: 'ui-components/progress-bar-circle',
	component: 'UiComponentsProgressBarCircleComponent',
};

export const Default = {
	render: (args) => {
		return {
			template: hbs`
				<UiComponents::ProgressBarCircle
				@wsLength={{this.wsLength}}
				@wsTotal={{this.wsTotal}}
				@bannerText={{this.bannerText}}
				@shrinkIcon={{this.shrinkIcon}}
				/>
				`,
			context: {
				...args,
			},
		};
	},

	name: 'Default',

	argTypes: {
		wsLength: {
			description: 'number of completed items',
			type: 'number',
		},

		wsTotal: {
			description: 'number of total items',
			type: 'number',
		},

		bannerText: {
			description: 'Banner text shown on expanding progress bar',
			type: 'string',
		},

		shrinkIcon: {
			description: 'Icon shown to click for collapsing banner',
			type: 'string',
		},
	},

	args: {
		wsLength: 5,
		wsTotal: 25,
		bannerText: 'of 25 workspaces utilized',
		shrinkIcon: 'shrink-bar',
	},
};

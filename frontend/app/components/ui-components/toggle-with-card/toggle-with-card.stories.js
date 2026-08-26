import { hbs } from 'ember-cli-htmlbars';
import { action } from '@storybook/addon-actions';

export default {
	title: 'ui-components/toggle-with-card',
	component: 'UiComponentsToggleWithCard',
	parameters: {
		docs: {
			description: {
				component:
					'Rectangle card with toggle input field with title and description. Additional content is available.',
			},
		},
	},
};

export const Default = {
	render: (args) => {
		return {
			template: hbs`
		<UiComponents::ToggleWithCard
			@option={{this.option}}
			@isSelected={{this.isSelected}}
			@onToggleCardChange={{this.onToggleCardChange}}
		/>
	  `,
			context: {
				option: args.option,
				isSelected: args.isSelected,
				onToggleCardChange: args.onToggleCardChange,
			},
			argTypes: {
				option: {
					control: 'object',
					description: 'Object containing option properties',
				},
				isSelected: {
					control: 'boolean',
					description: 'Controls if the radio input is selected',
				},
				onClickToggleCard: {
					type: 'function',
					description:
						'The action triggered when the card or input field is clicked.',
				},
			},
			args: {
				option: {
					name: 'option1',
					title: 'Toggle Option 1',
					desc: 'This is a description for option 1.',
					showTag: true,
					tagType: 'info',
					tagName: 'New',
				},
				isSelected: false,
				onClickToggleCard: () => action('Toggle input clicked')(),
			},
		};
	},
};

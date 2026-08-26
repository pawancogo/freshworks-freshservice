import { hbs } from 'ember-cli-htmlbars';

export default {
	title: 'ui-components/color-label',
	component: 'UiComponentsColorLabel',
	parameters: {
		docs: {
			description: {
				component:
					'The ColorLabel component displays a colored label alongside a text label. It allows customization of the color style and additional classes for styling purposes.',
			},
		},
	},
};

export const Default = {
	render: (args) => {
		return {
			template: hbs`
            <UiComponents::ColorLabel @option={{this.option}} @class={{this.class}} />
        `,
			context: {
				...args,
			},
		};
	},

	name: 'Default',

	argTypes: {
		class: {
			type: 'string',
			description:
				'Additional CSS classes to apply to the color label wrapper.',
		},
		option: {
			type: { name: 'object', required: true },
			description:
				'An object containing the properties for the label, including the name.',
			control: {
				type: 'object',
			},
		},
	},

	args: {
		class: 'custom-class',
		option: { name: 'Red Label', color: '#FF0000' },
	},
};
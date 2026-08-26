import { hbs } from 'ember-cli-htmlbars';

export default {
	component: 'UiComponentsFormFieldsLinkHint',
	parameters: {
		docs: {
			description: {
				component: `This component will take hint object as parameters and render a hint with a link.
								The hint object should contain the href, text, icon, classes and iconClass.
								The icon, classes and iconClass are optional parameters.`,
			},
		},
	},
};

export const Default = {
	render: (args) => {
		return {
			template: hbs`
							<UiComponents::FormFields::LinkHint
								@hint = {{hint}}
							/>
            `,
			context: {
				...args
			},
		};
	},

	name: 'Default',

	argTypes: {
		hint: {
			type: { name: 'object', required: true },
			description: 'hint is the object which contains the hint text and the link',
		},
	},

	args: {
		hint: {
			href: 'https://example.com',
			text: 'Example Link',
			icon: 'new-tab',
			classes: 'default-class',
			iconClass: 'icon-class',
		},
	},
};

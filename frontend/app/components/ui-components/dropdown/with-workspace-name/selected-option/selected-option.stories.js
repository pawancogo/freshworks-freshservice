import { hbs } from 'ember-cli-htmlbars';

export default {
	title: 'ui-components/dropdown/with-workspace-name/selected-option',
	component: 'AutocompleteFieldSelectedOptionComponent',
};

export const Default = {
	render: (args) => {
		return {
			template: hbs`
        <UiComponents::Dropdown::WithWorkspaceName::SelectedOption
          @option={{this.option}}
        />`,
			context: {
				...args,
			},
		};
	},

	name: 'SelectedOption',

	argTypes: {
		option: {
			control: 'object',
			description: 'Object representing the option to be displayed',
		},
	},

	args: {
		option: {
			id: 1,
			value: 'Option 1',
			workspace: {
				id: 1,
				name: 'Workspace 1',
				logoId: 1,
			},
		},
	},
};

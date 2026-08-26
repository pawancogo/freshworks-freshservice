import { hbs } from 'ember-cli-htmlbars';

export default {
	title: 'ui-components/dropdown/with-workspace-name/select-option',
	component: 'AutocompleteFieldSelectOptionComponent',
};

export const Default = {
	render: (args) => {
		return {
			template: hbs`
        <UiComponents::Dropdown::WithWorkspaceName::SelectOption
          @options={{this.options}}
        />`,
			context: {
				...args,
			},
		};
	},

	name: 'SelectOption',

	argTypes: {
		options: {
			control: 'array',
			description: 'Array of options to be displayed in the autocomplete',
		},
	},

	args: {
		options: [
			{
				id: 1,
				value: 'Option 1',
				workspace: {
					id: 1,
					name: 'Workspace 1',
					logoId: 1,
				},
			},
			{
				id: 2,
				value: 'Option 2',
				workspace: {
					id: 1,
					name: 'Workspace 1',
					logoId: 2,
				},
			},
		],
	},
};

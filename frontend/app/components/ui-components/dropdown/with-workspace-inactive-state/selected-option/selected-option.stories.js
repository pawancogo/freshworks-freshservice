import { hbs } from 'ember-cli-htmlbars';

export default {
	title: 'ui-components/dropdown/with-workspace-inactive-state/selected-option',
	component:
		'UiComponents::Dropdown::WithWorkspaceInactiveState::SelectedOption',
	parameters: {
		docs: {
			description: {
				component:
					"This component represents a selected option in a dropdown, specifically designed to handle workspace inactive states. It displays the name of the option and, if the option's state is inactive, it shows a tooltip indicating the client is deactivated.",
			},
		},
	},
};

export const Default = {
	render: (args, { globals: { loadTranslations } }) => {
		return {
			template: hbs`
				<UiComponents::Dropdown::WithWorkspaceInactiveState::SelectedOption
					@option={{this.option}}
				/>
      `,

			context: {
				...args,
				loadTranslation: loadTranslations(),
			},
		};
	},

	name: 'Default',

	argTypes: {
		option: {
			type: 'object',
			description: 'The option object containing details like name and state.',
		},
	},

	args: {
		option: {
			id: 1,
			name: 'Workspace 1',
			state: 'inactive',
		},
	},
};

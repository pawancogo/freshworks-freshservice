import { hbs } from 'ember-cli-htmlbars';

export default {
	component: 'AppComponentsUsersGroupsSelect',
	parameters: {
		docs: {
			description: {
				component: `This component will take modules array as parameters and render a multi select dropdown with the tabs and corresponding options.
								All initial data fetching and searching functionalities are handled in the component.
								Possible module parameters are => 'agents', 'requesters', 'agentGroups', 'users'.
								If 'users' is passed, then user tab will contain both agents and requesters options.
								Additional data filtering can also be done in the parent method as per requirement.
								This component can be used both with form-serve and as a standalone component.`,
			},
		},
	},
};

export const Default = {
	render: (args, { globals: { loadTranslations } }) => {
		return {
			template: hbs`
							{{#if this.translationsLoaded}}
								<AppComponents::UsersGroupsSelect
									@object = {{object}}
									@propertyName = {{propertyName}}
									@formScope = {{formScope}}
									@modules = {{modules}}
									@onOptionChange = {{onUpdateValue}}
									@filterOptions = {{filterOptions}}
									@disabled = {{disabled}}
									@placeholder = {{t "fs.tickets.oncall_details.add_responders_placeholder" }}
									@label = {{label}}
									@required = {{required}}
								/>
							{{/if}}
            `,
			context: {
				...args,
				loadTranslations: loadTranslations(),
			},
		};
	},

	name: 'Default',

	argTypes: {
		object: {
			type: { name: 'object', required: true },
			description: 'Object in which the values will be stored',
		},
		propertyName: {
			description:
				'Property of the object in which the list of values will be stored',
			type: { name: 'string' },
		},
		formScope: {
			description: 'Formscope of the multi select',
			control: { disable: true },
			type: { name: 'object' },
		},
		modules: {
			description:
				'It takes an array of modules which will appear as tabs. Accepted values are agents, agentGroups, requesters, users. If users is passed, make sure agents and requesters are not passed also.',
			type: { name: 'array', required: true },
		},
		onOptionChange: {
			description:
				'Action which will be triggered when a value is selected from the dropdown',
			control: { disable: true },
			type: { name: 'method' },
		},
		filterOptions: {
			description:
				'If any additional filtering of data is required for the options, this action can be defined',
			control: { disable: true },
			type: { name: 'method' },
		},
		disabled: {
			description: 'Indicates whether the multi select is disabled or not',
			type: { name: 'boolean' },
		},
		placeholder: {
			description: 'Placeholder text for the input box',
			type: { name: 'string' },
		},
		label: {
			description: 'Label for the multi select',
			type: { name: 'string' },
		},
		required: {
			description:
				'Indicates whether the multi select value is required or not',
			type: { name: 'boolean' },
		},
	},

	args: {
		object: { responders: [] },
		formScope: { showErrorMessage: true },
		modules: ['agentGroups', 'agents'],
		disabled: false,
		required: true,
		label: 'Label',
		propertyName: 'responders',
	},
};

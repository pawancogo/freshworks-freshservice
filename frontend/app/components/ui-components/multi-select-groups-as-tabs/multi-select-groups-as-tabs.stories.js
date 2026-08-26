import { hbs } from 'ember-cli-htmlbars';

import { on } from '@ember/object/evented';
import { getOwner } from '@ember/application';

const createStoreMock = () => {
	return on('init', async function () {
		const context = getOwner(this);
		const agentGroupService = context.lookup('service:agentsGroups');
		this.set('agentGroupService', agentGroupService);
		await agentGroupService.taskInstance;
		const initialOptions = [
			{
				id: 'agents',
				groupName: 'Agents',
				options: agentGroupService.agents.toArray(),
			},
			{
				id: 'agentGroups',
				groupName: 'Groups',
				options: agentGroupService.groups.toArray(),
			},
		];
		this.set('options', initialOptions);
		this.set('object', { responders: [] });
	});
};

export default {
	component: 'UiComponentsMultiSelectGroupsAsTabs',
	parameters: {
		docs: {
			description: {
				component:
					'This component takes an array of objects with each object containing groupName and options. Each object is rendered as tab with groupName shown as Tab name and tab content will have all the options.',
			},
		},
	},
};

export const Default = {
	render: (args, { globals: { loadTranslations } }) => {
		return {
			template: hbs`
							{{#if (and agentGroupService.isFinished this.translationsLoaded)}}
								<UiComponents::MultiSelectGroupsAsTabs
									@propertyName = {{propertyName}}
									@formScope= {{formScope}}
									@options={{options}}
									@onOptionChange = {{onOptionChange}}
									@object = {{object}}
									@search = {{search}}
									@label = {{label}}
									@optionLabelPath = {{optionLabelPath}}
									@required = {{required}}
									@disabled = {{disabled}}
									@placeholder = {{placeholder}}
									@fieldClasses = {{fieldClasses}}
									@labelClasses = {{labelClasses}}
									@fieldActions = {{fieldActions}}
									@showHint = {{showHint}}
									@hintMessage = {{hintMessage}}
								/>
							{{/if}}
            `,
			context: {
				...args,
				createStoreMock: createStoreMock(),
				loadTranslations: loadTranslations(),
			},
		};
	},

	name: 'Default',

	argTypes: {
		propertyName: {
			description: 'Property of the object passed',
			type: { name: 'string', required: true },
		},
		formScope: {
			description: 'Formscope of the multi select',
			control: { disable: true },
			type: { name: 'object' },
		},
		options: {
			description: 'Options for the multi select',
			type: { name: 'array', required: true },
		},
		onOptionChange: {
			description:
				'Action which will be triggered when a value is selected from the dropdown',
			control: { disable: true },
			type: { name: 'method' },
		},
		object: {
			description: 'Object in which the values will be stored',
			type: { name: 'object', required: true },
		},
		search: {
			description:
				'Action which will be triggered when a value is searched in the input box',
			control: { disable: true },
			type: { name: 'method' },
		},
		label: {
			description: 'Label for the multi select',
			type: { name: 'string' },
		},
		optionLabelPath: {
			description: 'Label of the option which needs to be displayed',
			type: { name: 'string' },
		},
		required: {
			description:
				'Indicates whether the multi select value is required or not',
			type: { name: 'boolean' },
		},
		disabled: {
			description: 'Indicates whether the multi select is disabled or not',
			type: { name: 'boolean' },
		},
		placeholder: {
			description: 'Placeholder text for the input box',
			type: { name: 'string' },
		},
		fieldClasses: {
			description: 'Extra classes for the multi select field',
			type: { name: 'string' },
		},
		labelClasses: {
			description: 'Extra classes for the label of multi select field',
			type: { name: 'string' },
		},
		fieldActions: {
			description:
				'Defines actions which needs to be triggered for an operation',
			control: { disable: true },
			type: { name: 'object' },
		},
		showHint: {
			description: 'Show any custom hint message',
			type: { name: 'boolean' },
		},
		hintMessage: {
			description: 'Any custom hint message to be displayed',
			type: { name: 'string' },
		},
	},

	args: {
		propertyName: 'responders',
		formScope: { showErrorMessage: true },
		label: 'Label',
		optionLabelPath: 'nameWithType',
		required: true,
		disabled: false,
		placeholder: 'Add responders',
		showHint: false,
		hintMessage: 'Hint Message',
	},
};

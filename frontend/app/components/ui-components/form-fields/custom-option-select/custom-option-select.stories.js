import { hbs } from 'ember-cli-htmlbars';

export default {
	title: 'ui-components/form-fields/custom-option-select',
	component: 'Uicomponent::CustomOptionSelect',
	parameters: {
		docs: {
			description: {
				component:
					'The CustomOptionSelect takes a customComponent that will be used to render each option as well as the selected option(By default). The other options are similar to the PowerSelectField.',
			},
		},
	},
};

export const Default = {
	render: (args, { globals: { loadTranslations } }) => {
		return {
			template: hbs`
			 {{#if this.translationsLoaded }}
				<UiComponents::FormFields::CustomOptionSelect
					@schema={{this.schema}}
					@model={{this.model}}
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
		schema: {
			type: { name: 'object', required: true },
			description:
				'An object containing the configuration for the PowerSelectField, including paths, options, and other properties.',
			control: {
				type: 'object',
			},
			required: true,
		},
		model: {
			type: { name: 'object', required: true },
			description: 'The model object that the select field is bound to.',
		},
	},

	args: {
		schema: {
			optionValuePath: 'id',
			optionLabelPath: 'name',
			propertyName: 'selectedOption',
			searchEnabled: true,
			placeholder: 'Select an option...',
			disabled: false,
			label: 'Choose an option',
			labelClasses: 'label-class',
			fieldClasses: 'field-class',
			options: [
				{ id: 1, name: 'Investigating', color: '#FF5733' },
				{ id: 2, name: 'Analysis Done', color: '#28A745' },
				{ id: 3, name: 'Pending', color: '#FFC107' },
				{ id: 4, name: 'Monitoring', color: '#17A2B8' },
				{ id: 5, name: 'Resolved', color: '#6F42C1' },
			],
			fieldOptions: {
				customOptionComponent: 'ui-components/color-label',
        selectedItemComponent: 'ui-components/color-label'
			},
		},
		model: {
			selectedOption: null,
		},
	},
};
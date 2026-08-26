import { hbs } from 'ember-cli-htmlbars';
import { action } from '@storybook/addon-actions';

export default {
	title: 'app-components/select-incident',
	component: 'AppComponentsSelectIncident',
	parameters: {
		docs: {
			description: {
				component: 'This component displays a list of incidents with search functionality. Users can select an incident from the list.',
			},
		},
	},
};

export const Default = {
	render: (args, { globals: { loadTranslations } }) => {
		return {
			template: hbs`
				<AppComponents::SelectIncident
					@object={{this.object}}
					@property={{this.property}}
					@metaFields={{this.metaFields}}
					@searchPlaceholder={{this.searchPlaceholder}}
					@searchSuggestion={{this.searchSuggestion}}
					@emptyMessage={{this.emptyMessage}}
					@onIncidentSelect={{this.onIncidentSelect}}
				/>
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
			description: 'The object to bind the selected incident to.',
			type: { name: 'object', required: true },
		},
		property: {
			description: 'The property name on the object to store the selected incident.',
			type: { name: 'string', required: true },
		},
		metaFields: {
			description: 'Array of field names to display as meta information (e.g., source, due_by, priority).',
			type: { name: 'array' },
			control: { type: 'object' },
		},
		searchPlaceholder: {
			description: 'Placeholder text for the search input.',
			type: { name: 'string' },
		},
		searchSuggestion: {
			description: 'Heading text for search results.',
			type: { name: 'string' },
		},
		emptyMessage: {
			description: 'Message to display when no incidents are found.',
			type: { name: 'string' },
		},
		onIncidentSelect: {
			description: 'Callback function when an incident is selected.',
			action: 'onIncidentSelect',
		},
	},

	args: {
		object: { selectedIncident: null },
		property: 'selectedIncident',
		metaFields: ['source', 'due_by'],
		searchPlaceholder: 'fs.common.search_text',
		searchSuggestion: 'fs.common.matching_suggestions',
		emptyMessage: 'fs.common.no_results_found',
		onIncidentSelect: action('onIncidentSelect'),
	},
};

import { hbs } from 'ember-cli-htmlbars';
import EmberObject from '@ember/object';

export default {
	title: 'ui-components/card-table',
	component: 'UiComponentsCardTable',
	parameters: {
		docs: {
			description: {
				component: "The CardTable component is designed to display tabular data in a card format. It consists of a table header and body, allowing customization of columns and rows through passed arguments."
			}
		}
	}
};

export const Default = {
	render: (args, { globals: { loadTranslations } }) => {
		return {
			template: hbs`
				{{#if this.translationsLoaded }}
					<UiComponents::CardTable
						@label={{this.label}}
						@columns={{this.columns}}
						@rows={{this.rows}}
						@context={{this.context}}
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
		columns: {
			type: 'array',
			description: 'Array of column definitions, each containing label, width, and cellComponent.'
		},
		rows: {
			type: 'array',
			description: 'Array of row data objects, each representing a row in the table.'
		},
		context: {
			type: 'object',
			description: 'Contextual data passed to each cell, typically a model or data object.'
		}
	},

	args: {
		columns: [
			{ label: 'Name', width: '220px', valuePath: 'name' },
			{ label: 'Email', valuePath: 'email' },
			{ label: 'Location', valuePath: 'location' }
		],
		rows: [
			{ name: 'John Doe', email: 'john.doe@example.com', location: 'New York' },
			{ name: 'Jane Smith', email: 'jane.smith@example.com', location: 'Los Angeles' }
		],
		context: EmberObject.create({ id: 1, name: 'Sample Context' })
	},
};

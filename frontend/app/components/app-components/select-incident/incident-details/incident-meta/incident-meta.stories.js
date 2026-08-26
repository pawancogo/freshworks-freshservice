import { hbs } from 'ember-cli-htmlbars';

export default {
	title: 'app-components/select-incident/incident-details/incident-meta',
	component: 'AppComponentsSelectIncidentIncidentDetailsIncidentMeta',
	parameters: {
		docs: {
			description: {
				component: 'Internal sub-component that displays a label-value pair for incident metadata. Used within select-incident/incident-details.',
			},
		},
	},
};

export const Default = {
	render: (args, { globals: { loadTranslations } }) => {
		return {
			template: hbs`
				<AppComponents::SelectIncident::IncidentDetails::IncidentMeta
					@label={{this.label}}
					@value={{this.value}}
					@class={{this.class}}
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
		label: {
			description: 'The label text for the meta field.',
			type: { name: 'string' },
		},
		value: {
			description: 'The value to display for the meta field.',
			type: { name: 'string' },
		},
		class: {
			description: 'Optional CSS class to apply.',
			type: { name: 'string' },
		},
	},

	args: {
		label: 'Status',
		value: 'Open',
		class: '',
	},
};


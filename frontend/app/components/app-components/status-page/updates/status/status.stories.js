import { hbs } from 'ember-cli-htmlbars';
import { getOwner } from '@ember/application';
import { on } from '@ember/object/evented';

const createStoreMock = () => {
	return on('init', async function () {
		const context = getOwner(this);
		const store = context.lookup('service:store');
		const model = store.createRecord('status-update', {
			status: store.createRecord('status-page/disruption-status', {
				id: 1,
				name: 'resolved',
				color: '#4caf50',
			}),
		});

		this.set('model', model);
	});
};

export default {
	title: 'app-components/status-page/updates/status',
	component: 'AppComponents::StatusPage::Updates::Status',
	parameters: {
		docs: {
			description: {
				component:
					'The Status component displays a status or a text label with the provided color. It requires only one hex code, and the component itself adjusts the background, border, and text using different opacity levels.',
			},
		},
	},
};

export const Default = {
	render: (args, { globals: { loadTranslations } }) => {
		return {
			template: hbs`
			{{#if this.translationsLoaded}}
			<AppComponents::StatusPage::Updates::Status @model={{this.model}} />
			{{/if}}`,

			context: {
				...args,
				loadTranslations: loadTranslations(),
				createStoreMock: createStoreMock(),
			},
		};
	},

	name: 'Default',

	argTypes: {
		model: {
			type: {status: { name: 'object', required: true }},
			description: 'The model object containing status updates and update status.',
			control: { type: 'object' },
		},
	}
};
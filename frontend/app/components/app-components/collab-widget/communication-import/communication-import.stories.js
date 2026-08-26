import { hbs } from 'ember-cli-htmlbars';
import { action } from '@storybook/addon-actions';
import EmberObject from '@ember/object';
import { getOwner } from '@ember/application';
import { on } from '@ember/object/evented';
import { setProperties } from '@ember/object';

export default {
	title: 'app-components/collab-widget/communication-import',
	component: 'AppComponentsCollabWidgetCommunicationImport',
	parameters: {
		docs: {
			description: {
				component:
					'This component is responsible for importing communication transcripts. It allows users to add notes to a communication, select note types, and manage the visibility of the note (private/public). It also handles the loading state and displays success or error messages based on the outcome of the import operation.',
			},
		},
	},
};

const mockCurrentUser = () => {
	return on('init', async function () {
		const context = getOwner(this);
		const currentUser = context.lookup('service:current-user');

		setProperties(currentUser, {
			hasAbility: () => true,
			hasAbilities: () => true,
			hasScopedAbilities: () => true,
		});
	});
};

const mockCurrentAccount = () => {
	return on('init', async function () {
		const context = getOwner(this);
		const currentAccount = context.lookup('service:current-account');

		setProperties(currentAccount, {
			hasAllFeatures: () => true,
			hasTempFeature: () => true,
			hasFeature: () => true,
			hasAnyFeature: () => true,
		});
	});
};

const mockStore = () => {
	return on('init', async function () {
		const context = getOwner(this);
		const store = context.lookup('service:store');
		store.createRecord('conversation', {
			id: 1,
		});
	});
};

export const Default = {
	render: (args, { globals: { loadTranslations } }) => {
		return {
			template: hbs`
        {{#if this.translationsLoaded }}
          <AppComponents::CollabWidget::CommunicationImport
            @appKey={{this.appKey}}
            @communication={{this.communication}}
            @source={{this.source}}
            @toggleModal={{this.toggleModal}}
            @onImport={{this.onImport}}
            @closeImportCommunicationModal={{this.closeImportCommunicationModal}}
          >
            <div>Sample content for yield block</div>
          </AppComponents::CollabWidget::CommunicationImport>
        {{/if}}
      `,

			context: {
				...args,
				loadTranslations: loadTranslations(),
				mockCurrentAccount: mockCurrentAccount(),
				mockCurrentUser: mockCurrentUser(),
				mockStore: mockStore(),
			},
		};
	},

	name: 'Default',

	argTypes: {
		appKey: {
			type: 'string',
			description:
				'The key of the app for which communication is being imported',
		},
		communication: {
			type: 'object',
			description:
				'The communication object containing details of the communication to be imported',
		},
		source: {
			type: 'object',
			description:
				'The source object from which the communication is being imported',
		},
		toggleModal: {
			type: 'boolean',
			description: 'Boolean flag to toggle the visibility of the modal',
		},
		onImport: {
			type: 'function',
			description: 'Callback function to handle the import of communication',
		},
		closeImportCommunicationModal: {
			type: 'function',
			description: 'Callback function to close the import communications modal',
		},
	},

	args: {
		appKey: 'zoom',
		communication: EmberObject.create({
			id: 1,
			zoomMeetingInfo: {
				meetingId: '12345',
			},
		}),
		source: EmberObject.create({
			id: 1,
			constructor: {
				modelName: 'ticket',
			},
		}),
		toggleModal: true,
		onImport: () => action('Import function was called')(),
		closeImportCommunicationModal: () =>
			action('Close import communications model function was called')(),
	},
};

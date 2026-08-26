import { hbs } from 'ember-cli-htmlbars';
import { action } from '@storybook/addon-actions';
import EmberObject from '@ember/object';
import { getOwner } from '@ember/application';
import { on } from '@ember/object/evented';
import { setProperties } from '@ember/object';

export default {
	title: 'app-components/collab-widget/tools/zoom/communication-preview',
	component: 'CommunicationPreview',
	parameters: {
		docs: {
			description: {
				component:
					'The CommunicationPreview component is designed to display a preview of communication transcripts from Zoom meetings. It fetches and displays the largest available transcript file and provides options to download the transcripts. The component handles errors gracefully and displays appropriate messages to the user.',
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

export const Default = {
	render: (args, { globals: { loadTranslations } }) => {
		return {
			template: hbs`
        {{#if this.translationsLoaded }}
          <AppComponents::CollabWidget::Tools::Zoom::CommunicationPreview
            @source={{this.source}}
            @communication={{this.communication}}
            @communicationImportDetails={{this.communicationImportDetails}}
            @noteTypes={{this.noteTypes}}
            @selectedNoteType={{this.selectedNoteType}}
            @onNoteTypeChange={{this.onNoteTypeChange}}
          />
        {{/if}}
      `,

			context: {
				...args,
				loadTranslations: loadTranslations(),
				mockCurrentAccount: mockCurrentAccount(),
				mockCurrentUser: mockCurrentUser(),
			},
		};
	},

	name: 'Default',

	argTypes: {
		source: {
			type: 'object',
			description:
				'The source model containing the ID and model name for constructing API URLs.',
		},
		communication: {
			type: 'object',
			description:
				'The communication model containing details about the Zoom meeting.',
		},
		communicationImportDetails: {
			type: 'object',
			description:
				'Details related to the communication import process, including error messages.',
		},
		noteTypes: {
			type: 'array',
			description: 'Array of note types available for selection.',
		},
		selectedNoteType: {
			type: 'object',
			description: 'The currently selected note type.',
		},
		onNoteTypeChange: {
			type: 'function',
			description: 'Callback function triggered when the note type is changed.',
		},
	},

	args: {
		source: EmberObject.create({
			id: 1,
			constructor: { modelName: 'ticket' },
		}),
		communication: EmberObject.create({
			id: 1,
			zoomMeetingInfo: { meetingId: '123-456-789' },
		}),
		communicationImportDetails: EmberObject.create({
			communicationDetailsFailed: 'fs.errors.communication_details_failed',
			communicationPreviewFailed: 'fs.errors.communication_preview_failed',
		}),
		noteTypes: [
			{
				id: 'private',
				value: 'Private note',
				label: 'Add private note',
				optionLabel: 'Private note',
				icon: 'lock-white',
				dropdown_icon: 'lock',
				icon_class: 'private-note',
				description: 'Hidden to the customer',
			},
			{
				id: 'public',
				value: 'Public note',
				label: 'Add public note',
				optionLabel: 'Public note',
				icon: 'globe-white',
				dropdown_icon: 'globe',
				icon_class: 'public-note',
				description: 'Visible to the customer',
			},
		],
		selectedNoteType: EmberObject.create({
			id: 'private',
			value: 'Private note',
			label: 'Add private note',
			optionLabel: 'Private note',
			icon: 'lock-white',
			dropdown_icon: 'lock',
			icon_class: 'private-note',
			description: 'Hidden to the customer',
		}),
		onNoteTypeChange: action('Note type changed'),
	},
};

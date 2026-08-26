import { hbs } from 'ember-cli-htmlbars';
import EmberObject from '@ember/object';
import { getOwner } from '@ember/application';
import { on } from '@ember/object/evented';
import { setProperties } from '@ember/object';

export default {
	title: 'app-components/collab-widget/tools/zoom',
	component: 'AppComponentsCollabWidgetToolsZoom',
	parameters: {
		docs: {
			description: {
				component:
					'This component is designed to create, list, and delete Zoom meetings in widget and model. It includes logic for validation and displays notifications for updates.',
			},
		},
	},
};

const mockCurrentUser = () => {
	return on('init', async function () {
		const context = getOwner(this);
		const currentUser = context.lookup('service:current-user');

		setProperties(currentUser, {
			hasScopedAbilities: () => true,
		});
	});
};

const mockAutoRefreshRTS = () => {
	return on('init', function () {
		const context = getOwner(this);
		const mockService = {
			updates: {
				zoom: {
					visible: true,
					updatesCount: 3,
				},
			},
			resetChannelUpdates(channelType) {
				this.updates = {
					...this.updates,
					[channelType]: {
						updatesCount: 0,
						visible: false,
					},
				};
			},
		};

		context.register(
			'service:sockets.details-page-communications-rts',
			mockService,
			{ instantiate: false }
		);
	});
};

export const Default = {
	render: (args, { globals: { loadTranslations } }) => {
		return {
			template: hbs`
        {{#if this.translationsLoaded }}
					<div style="width: 400px;">
						<AppComponents::CollabWidget::Tools::Zoom
						@source={{this.source}} />
					</div>
        {{/if}}
      `,

			context: {
				...args,
				loadTranslations: loadTranslations(),
				mockCurrentUser: mockCurrentUser(),
				mockRTS: mockAutoRefreshRTS(),
			},
		};
	},

	name: 'Default',

	argTypes: {
		source: {
			type: 'object',
			description: 'The source object containing ticket details.',
		},
	},

	args: {
		source: EmberObject.create({ id: 1, constructor: { modelName: 'ticket' } }),
	},
};

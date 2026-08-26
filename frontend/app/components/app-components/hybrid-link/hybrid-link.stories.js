import { hbs } from 'ember-cli-htmlbars';
import { getOwner } from '@ember/application';
import { on } from '@ember/object/evented';
import { setProperties } from '@ember/object';

export default {
	title: 'app-components/hybrid-link',
	component: 'AppComponents::HybridLink',
	parameters: {
		docs: {
			description: {
				component:
					'The HybridLink component is used to render a link that conditionally uses either a standard anchor tag or an Ember LinkTo component based on the isReactPage argument. It allows for dynamic routing based on the provided arguments.',
			},
		},
	},
};

const mockCurrentAccount = () => {
	return on('init', async function () {
		const context = getOwner(this);
		const currentAccount = context.lookup('service:current-account');

		setProperties(currentAccount, {
			hasTempFeature: () => true,
		});
	});
};

export const Default = {
	render: (args, { globals: { loadTranslations } }) => {
		return {
			template: hbs`
        {{#if this.translationsLoaded }}
          <AppComponents::HybridLink
            @isReactPage={{this.isReactPage}}
            @route={{this.route}}
            @class={{this.class}}
          >
            Sample Text for Link
          </AppComponents::HybridLink>
        {{/if}}
      `,

			context: {
				...args,
				loadTranslations: loadTranslations(),
				mockCurrentAccount: mockCurrentAccount(),
			},
		};
	},

	name: 'Default',

	argTypes: {
		isReactPage: {
			type: 'boolean',
			description:
				'Determines if the link should be a React page link or an Ember route link.',
		},
		route: {
			type: 'string',
			description:
				'The URL or route name to navigate to when the link is clicked.',
		},
		class: {
			type: 'string',
			description: 'CSS class to apply to the link element.',
		},
	},

	args: {
		isReactPage: true,
		route: 'https://www.freshworks.com/freshservice/',
		class: 'link-class',
	},
};

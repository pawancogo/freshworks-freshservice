import { attribute, collection, create } from 'ember-cli-page-object';
import Sidebar from 'freshservice/tests/pages/components/app-components/side-bar';

export default create({
	scope: '.status-pg-status-embeds-list-main',
	header: {
		scope: '.status-embeds-header',
		title: {
			scope: '[data-test-id="title"]',
		},
		description: {
			scope: '[data-test-id="sub-title"]',
		},
	},
	tabs: {
		scope: '.tabs',
		tabsList: collection('.tabs__item__nav', {
			routeName: attribute('href'),
			title: {
				scope: '.tab-title',
			},
		}),
	},
	sidebar: {
		...Sidebar,
	},
});

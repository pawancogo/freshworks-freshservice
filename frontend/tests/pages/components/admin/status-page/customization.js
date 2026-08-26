import {
	attribute,
	collection,
  create
} from 'ember-cli-page-object';

export default create({
	scope: '.status-pg-customization-main',
	header: {
		scope: '.status-pg-customization-header',
		title: {
			scope: '[data-test-id="title"]'
		},
		description: {
			scope: '[data-test-id="sub-title"]'
		}
	},
	tabs: {
		scope: '.tabs',
		tabsList: collection('.tabs__item__nav', {
			routeName: attribute('href'),
			title: {
				scope: '.tab-title'
			}
		}),
		pageBrandingTab: {
			scope: '.tabs__item__nav[data-test-id="page-branding-pane-tab"]'
		}
	}
});

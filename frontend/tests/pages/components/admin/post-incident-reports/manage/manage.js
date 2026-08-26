import { collection, create, attribute } from 'ember-cli-page-object';

export default create({
	postIncidentReports: {
		scope: '[data-test-id="post-incident-reports-manage-container"]',
		postIncidentReportsTitle: {
			scope: '[data-test-id="post-incident-reports-title"]',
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
	},
});

import { collection, create } from 'ember-cli-page-object';

export default create({
	scope: '.tabs.associated-tabs',
	tab: collection('.tabs__item'),
	content: {
		alerts: {
			scope: '.service-associations-alert'
		},
		incidents: {
			scope: '.service-associations-incident'
		},
		changes: {
			scope: '.service-associations-change'
		}
	}
});

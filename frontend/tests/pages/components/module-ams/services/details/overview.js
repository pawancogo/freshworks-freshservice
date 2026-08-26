import {
	create,
	collection,
	text
} from 'ember-cli-page-object';

export default create({
	associatedAlerts: collection('.itom-associated-alert-list'),
	associatedIncidents: collection('.alert-associated-incident'),
	overviewContent: {
		scope: '.overview_content',
		title: text('.title'),
		description: text('p')
	},
	alertBanner: {
		scope: '.alert-banner',
		addIntegrations: {
			scope: 'button'
		}
	},
	attachmentList: collection('[data-test-id="attached-file"].list-file-item .file-name'),
	deleteAttachment: {
		scope: '[data-test-id="delete-btn"]'
	},
});

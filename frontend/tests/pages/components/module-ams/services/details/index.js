import { create, collection } from 'ember-cli-page-object';

const serviceDetailsHeader = create({
	scope: '.service-detail-header',
	buttons: {
		edit: {
			scope: '[data-test-id="service-edit-btn"]'
		}
	},
	title: {
		scope: '.title'
	},
	status: {
		scope: '[data-test-id="status-cell"]'
	},
	kebabMenu: {
		scope: '[data-test-id="drop-down-btn-more-dots"] button',
	},
	delete: {
		scope: '[data-test-id="open-delete-popup"]',
	},
	restore: {
		scope: '.push-right.deleted button:nth-child(2)'
	},
	deleteForever: {
		scope: '.push-right.deleted button:last-child'
	},
	tabs: {
		scope: '.section-title-tabs',
		overview: {
			scope: '[data-test-id="overview-tab"]'
		},
		relationships: {
			scope: '[data-test-id="relationships-tab"]'
		},
		associations: {
			scope: '[data-test-id="associations-tab"]'
		},
		alertConfigurations: {
			scope: '[data-test-id="alert-configurations-tab"]'
		}
	}
});

export default create({
	scope: '.services-details',
	sidebar: {
		options: collection('.sidebar-option'),
		agents: collection('.agent-info')
	}
});

export { serviceDetailsHeader };

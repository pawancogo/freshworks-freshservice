export default {
	scope: '[data-test-id="card-item"]',
	primaryAction: {
		scope: '[data-test-id="primary-action"]'
	},
	cardImg: {
		scope: '.card-item-img',
	},
	cardInfo: {
		scope: '.card-item-info',
		workspaceLogo: {
			scope: '[data-test-id="workspace-logo"]',
		},
		displayId: {
			scope: '[data-test-id="card-item-display-id"]',
		},
		subjectText: {
			scope: '.subject-text',
		},
	},
	cardDetails: {
		requesterName: {
			scope: '.requester-name',
		},
		createdAtTime: {
			scope: '.creation-and-due',
		},
	},
	cardStats: {
		statusValue: {
			scope: '[data-test-id="status-value"]',
		},
		priorityValue: {
			scope: '[data-test-id="priority-value"]',
		},
	},
};

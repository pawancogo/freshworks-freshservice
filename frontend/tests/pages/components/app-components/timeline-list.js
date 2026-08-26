import {
	collection, attribute
} from 'ember-cli-page-object';

export default {
	items: collection('[data-test-id="timeline-list-item"]', {
		content: {
			scope: '[data-test-id="item-content"]'
		}
	}),
	emptyMsg: {
		scope: '[data-test-id="timeline-list-empty-state"]',
		image: {
			scope: '.empty-state-img img',
			src: attribute('src')
		},
		message: {
			scope: '.empty-message'
		},
		button: {
			scope: '[data-test-id="timeline-action-btn"]'
		}
	}
};

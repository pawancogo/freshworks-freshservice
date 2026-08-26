import {
	create,
	attribute,
	collection,
	text
} from "ember-cli-page-object";

export default create({
	scope: '.status-pg-preview-pane-wrapper',
	style: attribute('style'),
	previewHeader: {
		scope: '.preview-header',
		supportDropdown: {
			scope: '[data-test-id="support-dropdown"]',
			trigger: {
				scope: '.ember-basic-dropdown-trigger'
			}
		}
	},
	timelineList: collection('[data-test-id="timeline-list"]', {
		items: collection('[data-test-id="timeline-list-item"]', {
			status: text('.timeline-list-status-container'),
			style: attribute('style'),
			description: text('.timeline-list-description'),
			timestamp: text('.timeline-list-description-container > div:first-child')
		})
	})

});
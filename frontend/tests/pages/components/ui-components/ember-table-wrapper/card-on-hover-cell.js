import {
	create
} from 'ember-cli-page-object';

export default create({
	hoverCard: {
		wrapper: {
			handleHoverCard: '.handle-hover-card',
			selector: '[data-test-id="card-on-hover-cell-wrapper"]',
			scope: '[data-test-id="card-on-hover-cell-wrapper"]',
		},
		content: {
			selector: '.card-on-hover-cell-content',
			scope: '.card-on-hover-cell-content.ember-tooltip-show',
		},
	},
	hoverCardsCollection: {
		firstHoverCard: {
			selector: '[data-test-id="wrapper-1"] [data-test-id="card-on-hover-cell-wrapper"]',
			cardContent: {
				scope: '[data-test-id="wrapper-1"] .card-on-hover-cell-content.ember-tooltip-show'
			}
		},
		secondHoverCard: {
			selector: '[data-test-id="wrapper-2"] [data-test-id="card-on-hover-cell-wrapper"]',
			cardContent: {
				scope: '[data-test-id="wrapper-2"] .card-on-hover-cell-content.ember-tooltip-show'
			}
		}
	}
});

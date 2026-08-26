import { collection, create } from 'ember-cli-page-object';

export default create({
	scope: '[data-test-id="relationship-map-view"]',
	flow: {
		scope: '[data-test-id="relationship-map-svg"]',
		pan: {
			scope: '[data-test-id="pan-container"]',
			node: collection('[data-test-id="node-box"]'),
			nodeName: collection('[data-test-id="node-name"]'),
			edge: collection('[data-test-id="map-link"]')
		},
	},
	actions: {
		scope: '.map-actions',
		reset: {
			scope: '[data-test-id="reset"]'
		},
		zoomIn: {
			scope: '[data-test-id="zoom-in"]'
		},
		zoomOut: {
			scope: '[data-test-id="zoom-out"]'
		}
	}
});

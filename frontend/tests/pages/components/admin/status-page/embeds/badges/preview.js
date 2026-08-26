import { attribute } from 'ember-cli-page-object';

const preview = {
	info_banner: {
		scope: '[data-test-id="fs-alert-id"]',
	},
	preview_container: {
		scope: '.badge-preview-container',
		style: attribute('style'),
		badge_type: {
			scope: '.preview-bottom .left-pane',
			compact: {
				svg: {
					scope: '.badge-type-compact-svg',
				},
				text: {
					scope: '.badge-type-compact-text',
				},
			},
			highlighted: {
				scope: '.badge-type-highlighted',
				label: {
					scope: '.status-label',
				},
				value: {
					scope: '.status-value',
				},
			},
			timestamp: {
				scope: '.timestamp',
			},
			tile: {
				scope: '.badge-type-tile',
				label: {
					scope: '.badge-tile-text'
				},
				timestamp: {
					scope: '.tile-timestamp'
				}
			}
		},
	},
};

export default preview;

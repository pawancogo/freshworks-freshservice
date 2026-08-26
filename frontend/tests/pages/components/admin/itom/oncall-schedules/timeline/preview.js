import { collection, hasClass, clickable } from 'ember-cli-page-object';

export default {
	timeline: {
		scope: '.timeline',
		info: {
			scope: '.timeline-info',
			isLoading: hasClass('loading'),
			range: {
				scope: '.timeline-range',
			},
			views: {
				scope: '.timeline-views',
				activeView: {
					scope: '.btn-primary',
				},
				dayViewBtn: {
					scope: '.btn:nth-child(1)',
					click: clickable(),
				},
				weekViewBtn: {
					scope: '.btn:nth-child(2)',
					click: clickable(),
				},
			},
		},
		main: {
			scope: '.timeline-main',
		},
		header: {
			scope: '.timeline-header',
		},
		layer: {
			scope: '.timeline-layer',
		},
		dates: collection('.timeline-date'),
		times: collection('.timeline-time'),
		prevBtn: {
			scope: '[data-test-btn="timeline-prev"]',
			click: clickable(),
		},
		nextBtn: {
			scope: '[data-test-btn="timeline-next"]',
			click: clickable(),
		},
		layers: collection('.layer', {
			name: {
				scope: '.layer-name',
			},
			loading: {
				scope: '.layer-loading',
			},
		}),
		shiftEvents: collection('.shift-event-box', {
			isOldShift: hasClass('old-shift'),
			event: {
				scope: '.shift-event',
				isOverride: hasClass('override'),
				click: clickable(),
			},
		}),
		shiftEvent: collection('.shift-event-box', {
			btn: {
				scope: '.shift-event',
				click: clickable(),
			},
		}),
		provideCoverageBtn: {
			scope: '.provide-coverage',
			click: clickable(),
		},
		saveOverrideBtn: {
			scope: '[data-test-id="override-save-btn"]',
			click: clickable(),
		},
		deleteOverrideBtn: {
			scope: '[data-test-id="override-delete-btn"]',
			click: clickable(),
		},
	},
	deleteModal: {
		scope: '.ember-modal-dialog',
		confirmBtn: {
			scope: '[data-test-id="modal-submit"]',
			click: clickable(),
		},
	},
	deleteOverrideConfirmationBtn: {
		scope: '[data-test-id="modal-submit"]',
		click: clickable(),
	},
}
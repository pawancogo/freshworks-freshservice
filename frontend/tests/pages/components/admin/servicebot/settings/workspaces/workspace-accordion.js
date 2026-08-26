import {
	clickable,
	collection,
	create,
	hasClass,
	isVisible,
	text,
	property
} from 'ember-cli-page-object';

export default create({
	accordion: {
		scope: '.multiws-accordion',
		isVisible: isVisible(),
		items: collection('.ui-accordion-item', {
			title: text('.multiws-title'),
			isExpanded: hasClass('ui-accordion-item-expanded'),
			emptyFeaturesList: {
				scope: '[data-test-id="empty-features-list"]',
				isVisible: isVisible(),
				text: text()
			},
			trigger: {
				scope: '.ui-accordion-header-trigger',
				click: clickable()
			},
			vaToggle: {
				scope: '[data-test-id="virtual_agent-config-card"] .toggle-switch input',
				click: clickable()
			},
			testPeriodLaunchAll: {
				scope: '.testperiod-launchall-prompt',
				isVisible: isVisible()
			},
			authBanner: {
				scope: '[data-test-id="reauth-banner"]',
				isVisible: isVisible(),
				authButton: {
					scope: '[data-test-id="authorize-button"]',
					click: clickable()
				}
			},
			actions: {
				scope: '.multiws-actions',
				trigger: {
					click: clickable('.multiws-actions-trigger')
				},
				notification: {
					scope: '.multiws-view-notification',
					click: clickable()
				},
				delete: {
					scope: '.delete-ws-option',
					click: clickable(),
					isDisabled: property('disabled'),
					hover: () => {
						const element = document.querySelector('.delete-option-wrapper');
						if (element) {
							const event = new MouseEvent('mouseenter', {
								bubbles: true,
								cancelable: true
							});
							element.dispatchEvent(event);
						}
					}
				},
				tooltip: {
					scope: '.ember-tooltip-show',
					isVisible: isVisible(),
					text: text()
				},

				customizeBtn: {
					scope: '[data-test-id="customize_bot_btn"]',
					isVisible: isVisible(),
					click: clickable()
				}
			}
		})
	}
});

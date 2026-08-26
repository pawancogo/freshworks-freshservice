import { create, fillable, clickable, isVisible, property, collection, text, focusable } from 'ember-cli-page-object';

const Selectors = {
	removeSharerBtn: '[data-test-id="remove-sharer-btn"]',
	addSharerBtn: '[data-test-id="add-sharer-submit-btn"]',
	notificationOnBtn: '[data-test-id="mute-notification-on"]',
	notificationOffBtn: '[data-test-id="mute-notification-off"]',
	copyLinkBtn: '.copy-link-btn'
};

export default create({
	openDropdown: clickable('.share-action-dropdown [data-test-id="share-action-dropdown-trigger"]'),
	isModalRendered: isVisible('.share-action-dropdown-content'),
	sharerList: {
		scope: '.sharer-list',
		cards: collection('.sharer-card', {
			name: text('.share-card--info-name'),
			email: text('.share-card--info-email'),
			removeSharerBtn: {
				isVisible: isVisible(Selectors.removeSharerBtn),
				click: clickable(Selectors.removeSharerBtn)
			},
			notification: {
				on: {
					isVisible: isVisible(Selectors.notificationOnBtn),
					click: clickable(Selectors.notificationOnBtn)
				},
				off: {
					isVisible: isVisible(Selectors.notificationOffBtn),
					click: clickable(Selectors.notificationOffBtn)
				}
			}
		})
	},
	addSharer: {
		scope: '.add-sharer-container',
		searchFillIn: fillable('.ember-power-select-trigger-multiple-input'),
		options: collection('.ember-power-select-multiple-list .ember-power-select-option', {
			select: clickable('')
		}),
		addButton: {
			isVisible: isVisible(Selectors.addSharerBtn),
			disabled: property('disabled', Selectors.addSharerBtn),
			click: clickable(Selectors.addSharerBtn)
		}
	},
	copyPublicLink: {
		scope: '.copy-public-link-container',
		copyLinkBtnSelector: Selectors.copyLinkBtn,
		copyBtn: {
			isVisible: isVisible(Selectors.copyLinkBtn)
		}
	},
	autoclose: {
		focus: focusable('[data-test-id="share-action-focus-autoclose"]')
	}
});

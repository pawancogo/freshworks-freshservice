import { create, clickable, isVisible, is, hasClass, collection, text } from 'ember-cli-page-object';

export default create({
	isModalVisible: isVisible('.grant-entity-modal'),
	usersList: {
		scope: '.ember-modal-body',
		cards: collection('.sharer-card', {
			checkbox: {
				toggle: clickable('#ui-component-check-box-input'),
				isChecked: is(':checked', '#ui-component-check-box-input')
			},
			name: text('.share-card--info-name'),
			email: text('.share-card--info-email')
		})
	},
	skipBtn: {
		click: clickable('[data-test-id="modal-cancel"]')
	},
	shareBtn: {
		click: clickable('[data-test-id="modal-submit"]'),
		isDisabled : hasClass('disabled', '[data-test-id="modal-submit"]')
	}
});

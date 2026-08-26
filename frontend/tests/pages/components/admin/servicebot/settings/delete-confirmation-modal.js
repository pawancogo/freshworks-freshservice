import {
	create, isVisible, text, collection, clickable
} from 'ember-cli-page-object';

const SELECTORS = {
	DELETE_CONFIRMATION_POPUP: '.uninstall-modal',
	CONFIRM_UNINSTALL_BUTTON: '[data-test-id="modal-submit"]',
	CANCEL_UNINSTALL_BUTTON: '[data-test-id="modal-cancel"]',
	MODAL_TITLE: '.ember-modal-header .title',
	ALERT: '.fs-alert',
	ALERT_TEXT: '.content',
	SUBMIT_TEXT: '[data-test-id="modal-submit"]', //!this need to be removed
	DESCRIPTION_TEXT: '[data-test-id="description-text"]',
	DESCRIPTION_FOOTER: '[data-test-id="description-footer"]',
	FEATURES_LIST: '[data-test-id="features-list"] li'
}

export default create({
	scope: SELECTORS.DELETE_CONFIRMATION_POPUP,
	isVisible: isVisible(),
	titleText: text(SELECTORS.MODAL_TITLE),
	alert: {
		scope: SELECTORS.ALERT,
		isVisible: isVisible(),
		text: text(SELECTORS.ALERT_TEXT)
	},
	submitText: text(SELECTORS.SUBMIT_TEXT),
	descriptionText: text(SELECTORS.DESCRIPTION_TEXT),
	descriptionFooter: text(SELECTORS.DESCRIPTION_FOOTER),
	featuresTitles: collection(SELECTORS.FEATURES_LIST, {
		title: text()
	}),
	cancelButton:{
		scope: SELECTORS.CANCEL_UNINSTALL_BUTTON,
		click: clickable()
	},
	submitButton:{
		scope: SELECTORS.CONFIRM_UNINSTALL_BUTTON,
		click: clickable()
	}
});

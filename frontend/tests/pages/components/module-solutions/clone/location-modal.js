import {
	create, text, clickable, isVisible
} from 'ember-cli-page-object';

const SELECTORS = {
	MODAL: '.clone-location-modal',
	TITLE: '[data-test-id="clone-location-modal-title"]',
	FORM: '[data-test-id="clone-location-form"]',
	INFO_MESSAGE: '.inline-messages-info',
	CANCEL_BUTTON: '[data-test-id="clone-location-cancel"]',
	FOLDER_LOCATION_CONTAINER: '.clone-folder-location-container',
	BACK_BUTTON_CONTAINER: '#folder-loc-back-btn-container',
	FOOTER_CONTAINER: '#folder-form-footer'
};

export default create({
	scope: SELECTORS.MODAL,
	isVisible: isVisible(),
	title: text(SELECTORS.TITLE),
	form: {
		scope: SELECTORS.FORM,
		isVisible: isVisible()
	},
	infoMessage: {
		scope: SELECTORS.INFO_MESSAGE,
		isVisible: isVisible(),
		text: text()
	},
	cancelButton: {
		scope: SELECTORS.CANCEL_BUTTON,
		isVisible: isVisible(),
		click: clickable()
	},
	folderLocationContainer: {
		scope: SELECTORS.FOLDER_LOCATION_CONTAINER,
		isVisible: isVisible()
	}
});

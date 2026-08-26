import {
	create, clickable, isVisible
} from 'ember-cli-page-object';

const SELECTORS = {
	CLONE_BUTTON: '[data-test-id="clone-article-btn"]',
	CLONE_CONFIRMATION_MODAL: '.article-clone-confirmation-modal',
	CLONE_LOCATION_MODAL: '.clone-location-modal'
};

export default create({
	cloneButton: {
		scope: SELECTORS.CLONE_BUTTON,
		isVisible: isVisible(),
		click: clickable()
	},
	cloneConfirmationModal: {
		scope: SELECTORS.CLONE_CONFIRMATION_MODAL,
		isVisible: isVisible()
	},
	cloneLocationModal: {
		scope: SELECTORS.CLONE_LOCATION_MODAL,
		isVisible: isVisible()
	}
});

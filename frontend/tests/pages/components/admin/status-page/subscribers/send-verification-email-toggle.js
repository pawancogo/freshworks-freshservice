import {
	property,
	clickable,
	create,
	isPresent,
	text,
} from 'ember-cli-page-object';

const SELECTORS = {
	ROOT: '.send-verification-email-toggle',
	DESCRIPTION: '.send-verification-email-description',
	INPUT: '.toggle-switch input[type="checkbox"]',
	MODAL: '.ember-modal-confirm',
};

export default create({
	scope: SELECTORS.ROOT,
	isVisible: isPresent(),
	description: text(SELECTORS.DESCRIPTION),
	isChecked: property('checked', SELECTORS.INPUT),
	toggle: clickable(SELECTORS.INPUT),
	confirmModal: {
		resetScope: true,
		scope: SELECTORS.MODAL,
		isVisible: isPresent(),
		title: text('#modal-title'),
		confirm: clickable('[data-test-id="modal-submit"]'),
		cancel: clickable('[data-test-id="modal-cancel"]'),
		text: text('[data-test-id="ui-modal-body"]'),
		hasBoldGroupNote: isPresent('.bold'),
	},
});

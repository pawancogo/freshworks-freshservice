import {
	property,
	clickable,
	create,
	isPresent,
	text,
} from 'ember-cli-page-object';

const SELECTORS = {
	ROOT: '.toggle-stakeholder-container',
	INPUT: 'input[type="checkbox"]',
	DESCRIPTION: '.toggle-stakeholder-description',
	MODAL: '.ember-modal-confirm',
};

export default create({
	scope: SELECTORS.ROOT,
	isVisible: isPresent(),
	isChecked: property('checked', SELECTORS.INPUT),
	title: text('.toggle-stakeholder-title'),
	description: text(SELECTORS.DESCRIPTION),
	toggle: clickable(SELECTORS.INPUT),
	confirmModal: {
		resetScope: true,
		scope: SELECTORS.MODAL,
		isVisible: isPresent(),
		confirm: clickable('[data-test-id="modal-submit"]'),
		cancel: clickable('[data-test-id="modal-cancel"]'),
		text: text('[data-test-id="ui-modal-body"]'),
	},
});

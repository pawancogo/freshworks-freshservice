import { create, isVisible, clickable, collection, text, triggerable } from 'ember-cli-page-object';

export default create({
	fieldListHeaderCells: collection('[data-test-id="fl-header-cell"]'),
	fieldList: collection('[data-test-id="fl-list-content"]', {
		name: text('[data-test-id="fl-name"]'),
		type: text('[data-test-id="fl-type"]'),
		source: text('[data-test-id="fl-source"]'),
		fieldName: text('[data-test-id="fl-field-name"]'),
		required: text('[data-test-id="fl-required"]'),
		identity: text('[data-test-id="fl-identity"]'),
		hoverContent: triggerable('mouseover', ''),
		clickDelete: clickable('+ .grouped-field-action [data-test-id="fl-delete"]'),
	}),
	getRemovedFieldLabel: (fieldName) => text(`[data-test-id="fl-removed-label-${fieldName}"]`),
	deleteModal: {
		scope: '.field-delete-modal',
		title: text('.title'),
		body: text('.ember-modal-body'),
		isCancelBtnVisible: isVisible('[data-test-id="modal-cancel"]'),
		isDeleteBtnVisible: isVisible('[data-test-id="modal-submit"]'),
		clickDelete: clickable('[data-test-id="modal-submit"]'),
	}
});

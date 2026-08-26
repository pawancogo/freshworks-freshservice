import { create, isVisible, hasClass, fillable, collection, clickable, text, value, triggerable } from 'ember-cli-page-object';

export default create({
	isEditButtonVisible: isVisible('[data-test-id="edit-bo"]'),
	isDeleteButtonVisible: isVisible('[data-test-id="deleteBusinessObject"]'),
	boTitle: text('.business-object-details-title'),
	boDescription: text('.bo-description'),
	clickEditButton: clickable('[data-test-id="edit-bo"]'),
	clickDeleteButton: clickable('[data-test-id="deleteBusinessObject"]'),
	clickEnhancedDeleteButton: clickable('[data-test-id="delete-bo"]'),

	objectFields: {
		isDisabled: hasClass('disabled', '.obj-fields'),
		isAddButtonVisible: isVisible('.add-object-field '),
	},

	boEditModal: {
		scope: '.business-object-modal',
		isVisible: isVisible(),
		title: value('[data-test-field-name="title"] input'),
		fillTitle: fillable('[data-test-field-name="title"] input'),
		titleErrorVisible: isVisible('.error'),
		submit: clickable('[data-test-id="modal-submit"]'),
	},

	boDeleteModal: {
		scope: '.bo-delete-modal',
		isVisible: isVisible(),
		submit: clickable('[data-test-id="modal-submit"]'),
	},

	boEnhancedDeleteModal: {
		scope: '.delete-bo-modal',
		isVisible: isVisible(),
		submit: clickable('[data-test-id="modal-submit"]'),
	},

	boFieldModal: {
		scope: '.bo-field-modal',
		isVisible: isVisible()
	},

	fieldList: collection('[data-test-id="fl-list-content"]', {
		name: text('[data-test-id="fl-name"]'),
		type: text('[data-test-id="fl-type"]'),
		source: text('[data-test-id="fl-source"]'),
		fieldName: text('[data-test-id="fl-field-name"]'),
		required: text('[data-test-id="fl-required"]'),
		identity: text('[data-test-id="fl-identity"]'),
		hoverContent: triggerable('mouseover', ''),
		clickDelete: clickable('[data-test-id="fl-delete"]'),
		click: clickable(this)
	})
});

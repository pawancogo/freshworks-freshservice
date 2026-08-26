import { dragSortList } from 'freshservice/tests/pages/components/drag-sort-list';
import { clickable, fillable, create, isVisible, value, count, collection, text, visitable, attribute } from 'ember-cli-page-object';

export default create({
	visitIndexPage: visitable('/solutions/categories/:id'),
	newForm: {
		exists: isVisible('[data-test-id="category-form"]'),
		// errors
		hasErrorName: isVisible('[data-test-field-name="name"] .form-field--errors'),
		// fields
		hasFieldName: isVisible('[data-test-field-name="name"] input'),
		hasFieldDescription: isVisible('[data-test-field-name="description"] textarea'),
		hasFieldWorkspaceId: isVisible('[data-test-field-name="workspaceId"]'),
		isFieldWorkspaceIdDisabled: attribute('aria-disabled', '[data-test-field-name="workspaceId"] .ember-power-select-trigger'),
		// inputs
		fillName: fillable('[data-test-field-name="name"] input'),
		fillDescription: fillable('[data-test-field-name="description"] textarea'),
		// get values
		nameValue: value('[data-test-field-name="name"] input'),
		descriptionValue: value('[data-test-field-name="description"] textarea'),
		// buttons
		save: clickable('[data-test-id="category-form-submit"]'),
		cancel: clickable('[data-test-id="modal-cancel"]')
	},
	editForm: {
		exists: isVisible('[data-test-id="category-form"]'),
		fillDescription: fillable('[data-test-field-name="description"] textarea'),
		// inputs
		editNameValue: value('[data-test-field-name="translations.zh-CN.name"] input'),
		editDescriptionValue: value('[data-test-field-name="translations.zh-CN.description"] textarea'),
		// buttons
		save: clickable('[data-test-id="category-form-submit"]'),
		cancel: clickable('[data-test-id="modal-cancel"]')
	},
	actions: {
		clickDelete: clickable('[data-test-id="category-delete-button"]'),
		clickEdit: clickable('[data-test-id="category-edit-button"]'),
		exists: isVisible('.category-actions'),
		itemsCount: count('.category-actions .btn'),
		deleteModal: {
			exists: isVisible('.category-delete-confirm-modal'),
			cancel: clickable('.category-delete-confirm-modal [data-test-id="modal-cancel"]'),
			submit: clickable('.category-delete-confirm-modal [data-test-id="modal-submit"]'),
			confirmName: fillable('[data-test-field-name="delete-category-confirm-input"] input'),
			invalidName: count('.category-name-validation .form-field--errors')
		}
	},
	reordering: {
		lib: { ...dragSortList({}, '.category-header'), scope: '#category-sorting' },
		list: collection('.category-list .category-item', {
			text: text('.category-title'),
			dragHandle: {
				scope: '.handle',
			},
			click: clickable('.category-header')
		}),
		compareList(orginalList, sortedList) {
			return JSON.stringify(orginalList) === JSON.stringify(sortedList);
		}
	}
});

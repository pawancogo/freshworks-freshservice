import {
	attribute,
	collection,
	create,
	text
} from 'ember-cli-page-object';
import AccordionInForm from 'freshservice/tests/pages/components/ui-components/accordion-in-form';

export default create({
	scope: '[data-test-field-name="status-page-custom-status-form"]', // Parent scope for the entire accordion

	accordions: collection('.render-component .accordion-in-form', { ...AccordionInForm,

		content: {

			list: collection('.sortable-item', {
				handle: {
					scope: '.drag-column'
				},
				deleteButton: {
					scope: '[data-test-id="delete-item"]'
				},
				nameField: {
					scope: '[data-test-field-name="name"] input',
					value: attribute('value')
				},
				colorField: {
					scope: '[data-test-field-name="color"] input',
					value: attribute('value')
				},
				colorPicker: {
					scope: '[data-test-id="color-input-wrapper"] input',
					value: attribute('value')
				},
				errorMessage: {
					scope: '.form-field--errors',
					text: text()
				}
			}),
			addListItem: {
				scope: '.add-list-item button'
			}
		}
	}),
	applyButton: {
		scope: '#status-page-customization-footer .form-button--submit',
		resetScope: true
	},

	cancelButton: {
		scope: '#status-page-customization-footer .form-button--reset',
		resetScope: true
	},

	discardModal: {
		scope: '.ember-modal-dialog',
		resetScope: true,
		discard: {
			scope: '[data-test-id="modal-submit"]'
		},
		cancel: {
			scope: '[data-test-id="modal-cancel"]'
		}
	}

});
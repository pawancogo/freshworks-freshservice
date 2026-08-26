import { create, fillable, clickable, isVisible, text, collection } from 'ember-cli-page-object';

const SELECTORS = {
	FORM: {
		NAME: '[data-test-field-name="status-maintenance-form"]',
		FIELDS: {
			TITLE: '[data-test-field-name="title"]',
			DESCRIPTION: '[data-test-field-name="description"]',
			START_DATE: '[data-test-field-name="startedAt"]',
			END_DATE: '[data-test-field-name="endedAt"]',
		},
		FIELD_INPUTS: {
			TITLE: '[data-test-field-name="title"] input',
			DESCRIPTION: '[data-test-field-name="description"] textarea',
		},
		SUBMIT: '[data-test-id="sm-form-submit"]'
	},
	DETAILS: {
		MODAL: '[data-test-id="status-maintenance-details-modal"]',
		MORE_BTN: '[data-test-id="more-options"]',
		EDIT_BTN: '[data-test-id="edit-btn"]',
		DELETE_BTN: '[data-test-id="delete-btn"]',

		MODAL_CLOSE_BTN: '[data-test-id="ember-modal-close"]',

		DELETE_CONFIRM_SUBMIT: '[data-test-id="cancel-confirmation-submit"]',

		UPDATE_LIST_LI: '.status-update-header',
		END_CONFIRMATION: {
			scope: '.status-maintenance-end-confirmation',
			statusId: {
				scope: '[data-test-field-name="statusId"]',
				placeholder: text('.ember-power-select-placeholder'),
				openDropdown: clickable('.ember-power-select-trigger'),
				options: collection('.ember-power-select-option', {
					text: text(),
				}),
				selectedItem: text('.ember-power-select-selected-item'),
			},
			message: {
				scope: '[data-test-field-name="message"]',
				inputField: {
					scope: 'textarea',
				},
			},
			MESSAGE_FIELD: {
				scope: '[data-test-field-name="message"]'
			},
			END_BUTTON: {
				scope: '[data-test-id="status-maintenance-end-form-submit"]'
			}
		},
	},

	POST_UPDATE: {
		MODAL: '[data-test-field-name="status-update-form"]',
		FIELDS: {
			MESSAGE: '[data-test-field-name="message"]',
			POSTED_ON: '[data-test-field-name="postedOn"]'
		},
		FIELD_INPUTS: {
			MESSAGE: '[data-test-field-name="message"] textarea'
		},
		CANCEL: '[data-test-id="post-update-cancel"]',
		SUBMIT: '[data-test-id="post-update-submit"]'
	}
}

export default create({
	SELECTORS: SELECTORS,

	form: {
		isOpen: isVisible(SELECTORS.FORM.NAME),
		fillTitle: fillable(SELECTORS.FORM.FIELD_INPUTS.TITLE),
		fillDescription: fillable(SELECTORS.FORM.FIELD_INPUTS.DESCRIPTION),
		clickSave: clickable(SELECTORS.FORM.SUBMIT)
	},

	details: {
		isOpen: isVisible(SELECTORS.DETAILS.MODAL),
		isMoreOptionsVisible: isVisible(SELECTORS.DETAILS.MORE_BTN),
		
		clickMore: clickable(SELECTORS.DETAILS.MORE_BTN),
		clickEdit: clickable(SELECTORS.DETAILS.EDIT_BTN),
		clickDelete: clickable(SELECTORS.DETAILS.DELETE_BTN),
		clickCloseModal: clickable(SELECTORS.DETAILS.MODAL_CLOSE_BTN),
		
		clickDeleteConfirm: clickable(SELECTORS.DETAILS.DELETE_CONFIRM_SUBMIT),

		updateListLiExists: isVisible(SELECTORS.DETAILS.UPDATE_LIST_LI),
		isDeleteVisible: isVisible(SELECTORS.DETAILS.DELETE_BTN),
		isEditVisible: isVisible(SELECTORS.DETAILS.EDIT_BTN),
	},

	postUpdate: {
		isOpen: isVisible(SELECTORS.POST_UPDATE.MODAL),
		
		fillMessage: fillable(SELECTORS.POST_UPDATE.FIELD_INPUTS.MESSAGE),
		
		clickCancel: clickable(SELECTORS.POST_UPDATE.CANCEL),
		clickSubmit: clickable(SELECTORS.POST_UPDATE.SUBMIT)
	}
});

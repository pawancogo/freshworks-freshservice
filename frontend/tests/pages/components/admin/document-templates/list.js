import { create, text, fillable, isVisible, clickable, collection, count } from 'ember-cli-page-object';
import { triggerEvent, click, waitFor, find } from '@ember/test-helpers';
import { clickTrigger } from 'ember-basic-dropdown/test-support/helpers';

export default create({

	pageBreadcrumbTitle: text('[data-test-id="breadcrumb-title"]'),
	infinityLoader: isVisible('.infinity-loader'),

	isTemplateListHeaderVisible: isVisible('.template-list-header'),
	templateListItems: collection('.template-list-item', {
		clickLinkedServiceItemsRemainingCount: clickable('.linked-service-item-quick-info-container button')
	}),

	isSignatureCreditsContainerVisible: isVisible('.signature-credits-container'),
	isSignatureUsageContainerVisible: isVisible('.usage-container'),
	isBuyCreditsLinkVisible: isVisible('#buy-credits'),

	emptyDocumentTemplateSection: isVisible('[data-test-id="no-template-section"]'),
	emptyPageText: text('[data-test-id="no-template-info"]'),
	addNewLinkText: text('[data-test-id="add-new-link"]'),
	addNewBtn: isVisible('[data-test-save="new-template"]'),
	addNewBtnText: text('[data-test-save="new-template"]'),

	pageText: text('[data-test-id="page-helptext"] [data-test-id="page-title"]'),
	pageInfo: text('[data-test-id="page-helptext"] [data-test-id="page-info"]'),
	formatLabel: text('[data-test-id="page-helptext"] [data-test-id="format-label"]'),
	uploadFormatLine1: text('[data-test-id="page-helptext"] [data-test-id="upload-format-line1"]'),
	uploadFormatLine2: text('[data-test-id="page-helptext"] [data-test-id="upload-format-line2"]'),
	uploadFormatLine3: text('[data-test-id="page-helptext"] [data-test-id="upload-format-line3"]'),
	helpLinkTitle: text('[data-test-id="page-helptext"] [data-test-id="help-link-title"]'),
	helpLinkText: text('[data-test-id="page-helptext"] [data-test-id="help-link-text"]'),

	useDocumentTemplatesLine1: text('[data-test-id="page-helptext"] [data-test-id="use-document-templates-line1"]'),
	useDocumentTemplatesLine2: text('[data-test-id="page-helptext"] [data-test-id="use-document-templates-line2"]'),
	useDocumentTemplatesLine3: text('[data-test-id="page-helptext"] [data-test-id="use-document-templates-line3"]'),
	recommendedUseCases: isVisible('[data-test-id="page-helptext"] .recommended-use-cases-container'),
	recommendedUseCasesHeader: text('[data-test-id="page-helptext"] .recommended-use-cases-header'),
	clickHowThisWorksVideo: clickable('[data-test-id="page-helptext"] .how-this-works-video'),
	howThisWorksVideo: isVisible('#how-this-works-video'),

	placeholderTitle: text('[data-test-id="placeholder-title"]'),
	placeholderHelpLine1: text('[data-test-id="helptext-line1"]'),
	placeholderHelpLine2: text('[data-test-id="helptext-line2"]'),

	fillName: fillable('[data-test-field-name="name"] input'),
	fillDescription: fillable('[data-test-field-name="description"] textarea'),
	clickAddDescription: clickable('[data-test-id="add-description"]'),
	descriptionError: text('.description-error .description-limit'),
	async addAttachment(fileName, type) {
		await triggerEvent('input#attach_file', 'change', { files:  [new File([fileName], fileName, { type: type })] });
	},
	pdfDocumentVisible: isVisible('.document-preview .pdfjs-pdf-viewer.all-pages-loaded'),
	esignPdfDocumentVisible: isVisible('.template-pages .pdfjs-pdf-viewer.all-pages-loaded'),
	noPreviewAttachment: isVisible('[data-test-id="no-preview-attachment"]'),
	maxPlaceholderError: isVisible('[data-test-id="max-placeholder-error"]'),
	invalidDocumentError: text('.placeholder-error.error-text'),
	addSignatureTab: clickable('.tabs-container [data-test-id="tab-1"]'),
	linkedServiceItemsModal: {
		isVisible: isVisible('.linked-service-items-modal'),
		clickCloseButton: clickable('.linked-service-items-modal .ember-modal-close'),
		serviceItems: collection('.linked-service-items-modal .linked-service-items-list .linked-service-item'),
		pages: collection('.linked-service-items-modal .linked-service-items-pagination [data-test-id="results-pagination"] li', {
			click: clickable('.pagination__link'),
			selectedPage: text('.pagination__link--active'),
		}),
	},
	isEsignSettingsBtnVisible: isVisible('[data-test-id="esign-settings-btn"]'),
	esignProviderDetails: count('[data-test-id="esign-provider-details"]'),
	isAppDisabledErrorInfoVisible: isVisible('.app-disabled-error-info'),
	attachmentVisible: isVisible('.list-file-item'),
	removeAttachment: clickable('.list-file-item [data-test-id="delete-btn"]'),
	confirmModalPrimaryBtn: clickable('[data-test-id="modal-submit"]'),
	placeholderChangeModal: {
		isVisible: isVisible('.placeholder-change-confirm-modal'),
		toggleCheckbox: clickable('.placeholder-change-confirm-modal .toggle-checkbox-switch input'),
		confirmButton: clickable('.placeholder-change-confirm-modal [data-test-id="modal-submit"]'),
		cancelButton: clickable('.placeholder-change-confirm-modal [data-test-id="modal-cancel"]'),
	},
	invalidFileTypeError: isVisible('[data-test-id="custom-invalid-ext-error"]'),
	isPlaceholderFieldsListVisible: isVisible('#placeholder-fields-list'),
	placeholderDataTypeChangeModal: {
		isVisible: isVisible('.data-type-change-warning-modal'),
		proceedButton: clickable('.data-type-change-warning-modal [data-test-id="modal-submit"]'),
		cancelButton: clickable('.data-type-change-warning-modal [data-test-id="modal-cancel"]'),
	},
	deleteDocumentOnTicketDeleteCheckbox: clickable('[data-test-id="delete-document-on-ticket-delete"] input'),

	emptyDataTypeWarningModal: {
		isVisible: isVisible('.empty-data-type-warning-modal'),
		proceedButton: clickable('.empty-data-type-warning-modal [data-test-id="modal-submit"]'),
		cancelButton: clickable('.empty-data-type-warning-modal [data-test-id="modal-cancel"]'),
	},

	/**
	 * Selects an option from the placeholder type dropdown by name and option index
	 * @param {string} name - The label/name of the placeholder field
	 * @param {number} optionIndex - The index of the option to select (0-based)
	 */
	async selectPlaceholderTypeOption(name, optionIndex) {
		const dropdownSelector = `[data-test-id="ph-type-select-dropdown-${name}"]`;
		const triggerSelector = `${dropdownSelector} .ember-basic-dropdown-trigger`;
		
		// Click the dropdown trigger
		await clickTrigger(triggerSelector);
		
		// Wait for dropdown to open
		await waitFor(`${dropdownSelector} .ember-basic-dropdown-content`);

		// Click the option at the specified index
		const optionSelector = `${dropdownSelector} .ember-power-select-option[data-option-index="${optionIndex}"]`;
		await click(optionSelector);
	},

	/**
	 * Sets or unsets a placeholder field as mandatory by clicking its checkbox
	 * @param {string} name - The label/name of the placeholder field
	 * @param {boolean} isMandatory - true to check the checkbox, false to uncheck it
	 */
	async setOrUnsetPlaceholderAsMandatory(name, isMandatory) {
		const containerSelector = `[data-test-id="ph-field-mandatory-checkbox-${name}"]`;
		const checkboxSelector = `${containerSelector} input[data-test-id="input-checkbox"]`;
		
		// Find the checkbox input element
		const checkbox = find(checkboxSelector);
		
		if (checkbox) {
			const isCurrentlyChecked = checkbox.checked;
			
			// If isMandatory is true, we want the checkbox checked
			// If isMandatory is false, we want the checkbox unchecked
			// Only click if the current state doesn't match the desired state
			if (isMandatory && !isCurrentlyChecked) {
				// Need to check: currently unchecked, want it checked
				await click(checkbox);
			} else if (!isMandatory && isCurrentlyChecked) {
				// Need to uncheck: currently checked, want it unchecked
				await click(checkbox);
			}
		}
	},

	/**
	 * Checks if the dropdown choices error message is visible for a placeholder field
	 * @param {string} name - The label/name of the placeholder field
	 * @returns {boolean} true if the error message is visible, false otherwise
	 */
	isDropdownChoicesErrorVisible(name) {
		const errorMessageSelector = `[data-test-id="dropdown-choices-error-message-${name}"]`;
		return isVisible(errorMessageSelector);
	},

	/**
	 * Clicks the configure choices button for a placeholder field
	 * @param {string} name - The label/name of the placeholder field
	 */
	async clickConfigureDropdownChoicesButton(name) {
		const configureButtonSelector = `[data-test-id="configure-choices-btn-${name}"]`;
		await click(configureButtonSelector);
	},

	getSelectedDataTypeByFieldName(name) {
		const dropdownSelector = `[data-test-id="ph-type-select-dropdown-${name}"]`;
		const selectedOptionSelector = `${dropdownSelector} .ember-power-select-selected-item .option-name`;
		return find(selectedOptionSelector).innerText.trim();
	},

});

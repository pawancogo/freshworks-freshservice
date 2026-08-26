import {
	clickable,
	create,
	isVisible,
	isPresent,
	hasClass,
	text,
	count,
	value,
	property,
	fillable,
	triggerable,
	attribute
} from "ember-cli-page-object";
import SelectIncident from 'freshservice/tests/pages/components/app-components/select-incident';
import formFields from "freshservice/tests/pages/components/utils/form-fields";

// Selectors
const SELECTORS = {

	BTN_BULK_ACTION_OPTION_ASSOCIATE_INCIDENT: "[data-test-id='btn-associate-incident']",
	BTN_BULK_ACTION_OPTION_RESOLVE: "[data-test-id='btn-mark-as-resolved']",

	MODAL: ".ember-modal-dialog.incident-association-modal",
	MODAL_CLOSE: ".incident-association-modal .ember-modal-close",
	MODAL_TITLE: ".incident-association-modal h3.title",

	BTN_CANCEL: "[data-test-id='modal-cancel']",

	RADIO_EXISTING_INC: ".toggle-radio-fields #existing-incident",
	RADIO_NEW_INC: ".toggle-radio-fields #new-incident",

	SECTION_TITLE: ".section-header",
	INCIDENT_CARD: ".incident-card",

	EXISTING_INCIDENT: {
		BTN_ASSOCIATE: "#association-footer [data-test-id='existing-inc-save-btn']",
		INPUT_SEARCH: ".search-incident-input",
		CLEAR_SEARCH_TEXT: ".search-input-wrapper .search-clear",
		RECENT_INCIDENT_LIST_TITLE: "[data-test-id='recent-incidents-list'] .section-header",
		NO_RESULTS: ".no-results"
	},

	NEW_INCIDENT: {
		FORM: ".ember-form.new-incident-form",
		SUBJECT: "[data-test-field-name='subject'] > input[type='text']",
		SUBJECT_VALIDATION_ERROR: "[data-test-field-name='subject'].form-field--has-errors .form-field--errors",
		DESCRIPTION: "[data-test-field-name='description'] .froala-editor-container [contenteditable='true']",
		DESCRIPTION_VALIDATION_ERROR: "[data-test-field-name='description'].form-field--has-errors .form-field--errors",
		PRIORITY: "[data-test-field-name='priority']",
		TAGS: "[data-test-field-name='tags']",
		GROUP: "[data-test-field-name='groupId']",
		STATUS: "[data-test-field-name='status']",
		STATUS_VALIDATION_ERROR: "[data-test-field-name='status'].form-field--has-errors .form-field--errors",
		BTN_ASSOCIATE: "#association-footer [data-test-id='new-inc-save-btn']",
	},
};

export default create({

	// text
	modalTitleText: text(SELECTORS.MODAL_TITLE),
	sectionTitle: text(SELECTORS.SECTION_TITLE),
	noResultsText: text(SELECTORS.EXISTING_INCIDENT.NO_RESULTS),
	subjectValidationError: text(SELECTORS.NEW_INCIDENT.SUBJECT_VALIDATION_ERROR),
	descriptionValidationError: text(SELECTORS.NEW_INCIDENT.DESCRIPTION_VALIDATION_ERROR),
	statusValidationError: text(SELECTORS.NEW_INCIDENT.STATUS_VALIDATION_ERROR),

	// isVisible
	isAssociationModalVisible: isVisible(SELECTORS.MODAL),
	isExistingIncRadioVisible: isVisible(SELECTORS.RADIO_EXISTING_INC),
	isNewIncRadioVisible: isVisible(SELECTORS.RADIO_NEW_INC),
	isSearchInputVisible: isVisible(SELECTORS.EXISTING_INCIDENT.INPUT_SEARCH),
	isCancelButtonVisible: isVisible(SELECTORS.BTN_CANCEL),
	isExistingIncAssociateBtnVisible: isVisible(SELECTORS.EXISTING_INCIDENT.BTN_ASSOCIATE),
	isNewIncAssociateBtnVisible: isVisible(SELECTORS.NEW_INCIDENT.BTN_ASSOCIATE),
	isNewIncFormVisible: isVisible(SELECTORS.NEW_INCIDENT.FORM),

	// isPresent
	isSectionTitlePresent: isPresent(SELECTORS.SECTION_TITLE),

	// property
	isExistingIncRadioChecked: property("checked", SELECTORS.RADIO_EXISTING_INC),
	isNewIncRadioChecked: property("checked", SELECTORS.RADIO_NEW_INC),

	// clickables
	clickNewIncRadio: clickable(SELECTORS.RADIO_NEW_INC),
	clickOnIncidentCardToSelect: clickable(SELECTORS.INCIDENT_CARD),
	clickOnExistingIncAssociateBtn: clickable(SELECTORS.EXISTING_INCIDENT.BTN_ASSOCIATE),
	clickMarkAsResolved: clickable(SELECTORS.BTN_BULK_ACTION_OPTION_RESOLVE),
	clickAssociateInc: clickable(SELECTORS.BTN_BULK_ACTION_OPTION_ASSOCIATE_INCIDENT),
	clickModalClose: clickable(SELECTORS.MODAL_CLOSE),
	clickSearchClear: clickable(SELECTORS.EXISTING_INCIDENT.CLEAR_SEARCH_TEXT),
	clickNewIncAssociateBtn: clickable(SELECTORS.NEW_INCIDENT.BTN_ASSOCIATE),

	// count
	numIncidentCards: count(SELECTORS.INCIDENT_CARD),

	// fillables
	fillSearchInput: fillable(SELECTORS.EXISTING_INCIDENT.INPUT_SEARCH),
	fillNewIncSubject: fillable(SELECTORS.NEW_INCIDENT.SUBJECT),
	fillDescription: fillable(SELECTORS.NEW_INCIDENT.DESCRIPTION),

	// triggerables
	triggerKeyUpOnSearchInput: triggerable("keyup", SELECTORS.EXISTING_INCIDENT.INPUT_SEARCH),

	// hasClass
	isIncidentCardActive: hasClass("active", SELECTORS.INCIDENT_CARD),

	// value
	searchInputValue: value(SELECTORS.EXISTING_INCIDENT.INPUT_SEARCH),
	subjectFieldValue: value(SELECTORS.NEW_INCIDENT.SUBJECT),

	// form fields
	formUtils: formFields,
	unarchiveButton: {
		scope: '[data-test-id="btn-mark-as-unarchive"]',
		isVisible: isVisible()
	},
	unarchiveModal: {
		scope: '.unarchive-alert-modal',
		isVisible: isVisible(),
		cancelButton: {
			scope: '[data-test-id="modal-cancel"]',
			isVisible: isVisible()
		},
		submitButton: {
			scope: '[data-test-id="modal-submit"]',
			isVisible: isVisible()
		}
	},

	deleteModal: {
		scope: '.delete-alert-modal',
		isVisible: isVisible(),
		cancelButton: {
			scope: '[data-test-id="modal-cancel"]',
			isVisible: isVisible()
		},
		submitButton: {
			scope: '[data-test-id="modal-submit"]',
			isVisible: isVisible()
		}
	},

	deleteButton: {
		scope: '[data-test-id="btn-delete"]',
		isVisible: isVisible()
	},

	bulkActionOptions: {
		scope: '.bulk-action-options',
		isVisible: isVisible(),
		toggleSuppressBtn: {
			scope: '[data-test-id="btn-suppress-alert"]',
			isDisabled: hasClass('disabled')
		}

	},

	markAsResolvedButtonWrapper: {
		scope: '#mark-as-resolved-btn-wrapper',
		isVisible: isVisible()
	},
	
	existingIncidents: SelectIncident, 
	clickExistingIncidentAssociateBtn: {
		scope: SELECTORS.EXISTING_INCIDENT.BTN_ASSOCIATE,
		isDisabled: attribute('disabled'),
		get isEnabled() {
			const disabled = this.isDisabled;
			return disabled === null || disabled === undefined;
		}
	},

});

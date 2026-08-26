import { create, attribute, isVisible, isHidden, fillable, clickable, count, collection, text, value, property, hasClass, triggerable } from 'ember-cli-page-object';
import { getter } from 'ember-cli-page-object/macros';
import { triggerEvent } from '@ember/test-helpers';
import { clickTrigger } from 'ember-power-select/test-support/helpers';

/** Custom multi BO lookup used for lazy pagination (FS-367326) tests — see mirage fixture `lf_multi_bo_set1`. */
export const LF_MULTI_BO_LAZY_PAGINATION_FIELD = '[data-test-field-name="customFields.lf_multi_bo_set1"]';

export default create({
	hasRequestor: isVisible('[data-test-field-name="requesterId"]'),
	hasAddNewRequesterLink: isVisible('[data-test-field-name="requesterId"] .add-new-requester-btn'),
	hasRequestedFor: isVisible('[data-test-field-name="requestedForId"]'),
	hasSubject: isVisible('[data-test-field-name="subject"]'),
	subjectText: text('[data-test-field-name="subject"] input'),
	subjectHidden: isHidden('[data-test-field-name="subject"]'),
	hasTypeField: isVisible('[data-test-field-name="type"]'),
	hasSource: isVisible('[data-test-field-name="source"]'),
	hasStatus: isVisible('[data-test-field-name="status"]'),
	hasUrgency: isVisible('[data-test-field-name="urgency"]'),
	hasImpact: isVisible('[data-test-field-name="impact"]'),
	hasPriority: isVisible('[data-test-field-name="priority"]'),
	hasGroup: isVisible('[data-test-field-name="groupId"]'),
	hasAssignedTo: isVisible('[data-test-field-name="responderId"]'),
	hasDepartment: isVisible('[data-test-field-name="departmentId"]'),
	hasDescription: isVisible('[data-test-field-name="description"]'),
	hasCategory: isVisible('[data-test-field-name="category"]'),
	hasTags: isVisible('[data-test-field-name="tags"]'),
	hasCustomTextField: isVisible('[data-test-field-name="customFields.cust_text"]'),
	hasCustomTextAreaField: isVisible('[data-test-field-name="customFields.cust_para"]'),
	hasCustomCheckboxField: isVisible('[data-test-field-name="customFields.cust_cb"]'),
	hasCustomNumberField: isVisible('[data-test-field-name="customFields.cust_number"]'),
	hasCustomDecimalField: isVisible('[data-test-field-name="customFields.cust_decimal"]'),
	hasCustomDateOnlyField: isVisible('[data-test-field-name="customFields.cust_date_only"]'),
	hasCustomDateTimeField: isVisible('[data-test-field-name="customFields.cust_date_time"]'),
	hasCustomNestedField: isVisible('[data-test-field-name="customFields.cust_dep_l1"]'),
	hasCustomDropdownField: isVisible('[data-test-field-name="customFields.cust_dd_1"]'),
	hasCustomMultiSelectDropdownField: isVisible('[data-test-field-name="customFields.msf_cust_multi_dd"]'),
	hasCustomSectionParentField1: isVisible('[data-test-field-name="customFields.cust_sec_parent_dd"]'), // dynamic section
	hasCustomSectionParentField2: isVisible('[data-test-field-name="customFields.cust_sec_parent_dd_2"]'), // dynamic section
	hasAddNewRequesterModal: isVisible('.add-new-requester-modal'),
	customContentFields: collection('.static-rich-text-field'),

	hasAttachFiles: isVisible('[data-test-id="ticket-new-form-attach-files"]'),
	hasAssociateAsset: isVisible('[data-test-id="ticket-new-form-associate-asset"]'),
	departmentText: text('[data-test-field-name="departmentId"] .ember-power-select-selected-item'),
	isDepartmentSelected: isVisible('[data-test-field-name="departmentId"] .ember-power-select-selected-item'),
	hasTemplates: isVisible('[data-test-field-name="template"]'),
	hasRecentTemplates: isVisible('.recent-templates'),
	hasCopyParentTicketDetails: isVisible('.capture-parent-ticket'),
	hasWorkspaceSelection: isVisible('[data-test-field-name="workspaceId"]'),
	selectedWorkspace: text('[data-test-field-name="workspaceId"] .ember-power-select-selected-item .ws-name'),
	hasAddNewRequesterWorkspaceSelection: isVisible('.add-new-requester-modal [data-test-field-name="workspaceId"]'),
	addNewRequesterSelectedWorkspace: text('.add-new-requester-modal [data-test-field-name="workspaceId"] .ember-power-select-selected-item .ws-name'),
	addNewRequesterWorkspaceSelectionDisabled: property('ariaDisabled', '.add-new-requester-modal [data-test-field-name="workspaceId"] .ember-basic-dropdown-trigger'),
	workspaceSelectionDisabled: property('ariaDisabled', '[data-test-field-name="workspaceId"] .ember-basic-dropdown-trigger'),


	hasBreadCrumbs: isVisible('#header-page-title-container'),
	hasNewTicketsForm: isVisible('.new-ticket-form-container'),
	hasEntityTemplateVisible: isVisible('.new-ticket-form-container .entity-template'),

	// Related Articles
	hasRelatedArticlesSection: isVisible('.new-page-related-articles'),
	isRelatedArticlesWidgetExpanded: hasClass('ui-accordion-item-expanded', '.new-page-related-articles .ui-accordion-item'),

	isRelatedArticlesListEmpty: isVisible('.new-page-related-articles [data-test-field-name="empty-state"]'),
	hasRelatedArticlesList: isVisible('.new-page-related-articles [data-test-field-name="article-list"]'),
	hasRelatedArticlesShowAllLink: isVisible('.new-page-related-articles [data-test-field-name="show-all-result-link"]'),
	toggleRelatedArticlesWidget: clickable('.new-page-related-articles.tcpr-widget .ui-accordion-header-trigger'),

	// Widgets
	hasAppsIconPane: isVisible('.ticket-new-sidebar .tcpr-widgets-icon'),

	fillSubject: fillable('[data-test-field-name="subject"] input'),
	fillDescription: fillable('.froala-editor-container .fr-element'),

	//Requester Field & Modal Dom elements
	requesterInput: clickable('[data-test-field-name="requesterId"] .ember-basic-dropdown-trigger'),
	requesterModalCreateButton: clickable('[data-test-id="add-new-requester-form-submit"]'),
	requesterModalCancelButton: clickable('.add-new-requester-modal [data-test-id="modal-cancel"]'),
	addNewRequesterLink: clickable('[data-test-field-name="requesterId"] .add-new-requester-btn'),
	fillRequesterInput: fillable('[data-test-field-name="requesterId"] .ember-power-select-search-input'),
	fillRequesterModalFirstName: fillable('[data-test-field-name="firstName"] input'),
	fillRequesterModalLastName: fillable('[data-test-field-name="lastName"] input'),
	fillRequesterModalEmail: fillable('[data-test-field-name="primaryEmail"] input'),
	fillRequesterMobilePhone:	fillable('[data-test-field-name="mobile"] input'),
	requesterMobilePhone:	isVisible('[data-test-field-name="mobile"] input'),

	requesterModalFirstNameDisabled: property('disabled', '[data-test-field-name="firstName"] input'),
	requesterMobilePhoneDisabled: property('disabled', '[data-test-field-name="mobile"] input'),
	requesterModalDeptDisabled: property('ariaDisabled', '[data-test-field-name="departmentId"] .ember-basic-dropdown-trigger'),
	requesterModalCreateButtonDisabled: property('disabled', '[data-test-id="add-new-requester-form-submit"]'),

	openAssetModal: clickable('[data-test-id="ticket-new-form-associate-asset"]'),
	assetCheckbox: clickable('.ui-component-check-box .ember-checkbox'),
	modalSubmit: clickable('[data-test-id="modal-submit"]'),
	modalCancel: clickable('[data-test-id="modal-cancel"]'),
	modalClose: clickable('[data-test-id="ember-modal-close"]'),
	removeAsset: clickable('[data-test-id="asset-delete-btn"]'),
	clearAppliedTemplate: clickable('.clear-template'),
	applyRecentTemplate: clickable('.recent-templates .recent-template-list-item button'),
	toggleCopyParentTktDetailsCheckbox: clickable('.capture-parent-ticket .ember-checkbox'),
	openWorkspaceDropdown: clickable('[data-test-field-name="workspaceId"]'),

	// Custom fields related
	fillCustomTextField: fillable('[data-test-field-name="customFields.cust_text"] input'),
	fillCustomParaField: fillable('[data-test-field-name="customFields.custom_para"] textarea'),
	fillCustomNumberField: fillable('[data-test-field-name="customFields.cust_number"] input'),
	fillCustomSection2TextField: fillable('[data-test-field-name="customFields.sec_2_text_1"] input'),
	fillSection3TextField: fillable('[data-test-field-name="customFields.sec_3_text_1"] input'),

	hasCustomParaError: isVisible('[data-test-field-name="customFields.custom_para"] .form-field--errors'),
	hasCustomTextError: isVisible('[data-test-field-name="customFields.cust_text"] .form-field--errors'),
	hasCustomSection2TextError: isVisible('[data-test-field-name="customFields.sec_2_text_1"] .form-field--errors'),

	// Insetup warning banner
	insetupBanner: isVisible('.draft-ws-info'),
	bannerCloseIcon: clickable('.draft-ws-info [data-test-id="fs-alert-close"]'), 

	async addAttachment(fileName) {
		await triggerEvent('input#attach_file', 'change', { files: [new Blob([fileName])] });
	},
	async dropAttachments(fileName) {
		await triggerEvent('[data-test-id="attachment-list-container-drag-drop"]', 'drop', {
			dataTransfer: {
				files: [new File([fileName], fileName)]
			}
		});
	},
	removeAttachment: collection('[data-test-id="attached-file"]', {
		deleteFile: clickable('.delete-file')
	}),
	async hoverElement(ele) {
		await triggerEvent(ele, 'mouseover');
	},

	save: clickable('.form-submit-btn'),
	submitDropDown: clickable('.form-submit-actions .ember-basic-dropdown-trigger'),
	saveAndNew: clickable('[data-test-id="submit-and-new"]'),
	saveAndClose: clickable('[data-test-id="submit-and-close"]'),
	cancelConfirmationSubmit: clickable('[data-test-id="cancel-confirmation-submit"]'),
	saveAndResolve: clickable('[data-test-id="submit-and-resolve"]'),
	cancel: clickable('[data-test-id="new-ticket-cancel"]'),
	closeAction: clickable('[data-test-id="ember-modal-close"]'),
	attachmentsCount: count('[data-test-id="attached-file"]'),
	assetsCount: count('[data-test-id="asset-card"]'),
	requesterFieldDetailsPage: isVisible(document.querySelector('.requester-details .user_name')),
	openCannedResponseModal: clickable('[data-cmd="insertCannedResponse"]'),
	hasCannedResponseModal: isVisible('.froala-canned-response-modal'),
	insertCannedResponseContent: clickable('.insert-canned-response'),
	descriptionContent: text('.froala-editor-container .fr-view'),
	insertCannedResponseWithAttachment: collection('.insert-canned-response'),
	hasFroalaEditor: isVisible('.fr-box'),

	// Add CC Field & Dom Elements
	addCCBtn: clickable('[id="add-cc-btn"]'),
	hideCCBtn: clickable('[id="hide-cc-btn"]'),
	addCCInput: clickable('[data-test-field-name="ccEmails"] .ember-basic-dropdown-trigger'),
	fillAddCCInput: fillable('[data-test-field-name="ccEmails"] .ember-power-select-trigger-multiple-input'),
	addCCEmail: triggerable('keydown', '[data-test-field-name="ccEmails"] .ember-power-select-trigger-multiple-input', { eventProperties: { keyCode: 13 } }),
	addCCText: text('[data-test-field-name="ccEmails"] .ember-power-select-multiple-option'),
	addCCValidationErrorText: text('[data-test-field-name="ccEmails"] .form-field--errors'),

	customTextFieldContent: value('[data-test-field-name="customFields.cust_text"] input[type="text"]'),
	customParaFieldContent: value('[data-test-field-name="customFields.cust_para"] textarea'),
	customCheckboxFieldValue: property('checked', '[data-test-field-name="customFields.cust_cb"] input'),

	section3TextField1Content: value('[data-test-field-name="customFields.sec_3_text_1"] input[type="text"]'),
	section3ParaField1Content: value('[data-test-field-name="customFields.sec_3_para_1"] textarea'),
	section3CheckboxFieldValue: property('checked', '[data-test-field-name="customFields.sec_3_cb_1"] input'),
	section3NumberFieldValue: value('[data-test-field-name="customFields.sec_3_num_1"] input[type="text"]'),
	section3DecimalFieldValue: value('[data-test-field-name="customFields.sec_3_decimal_1"] input[type="text"]'),

	section2TextField1Content: value('[data-test-field-name="customFields.sec_2_text_1"] input[type="text"]'),

	customNumberFieldIsRequired: isVisible('[data-test-field-name="customFields.cust_number"] .star'),
	validationFailedFields: attribute('data-test-field-name', '.form-field--has-errors', { multiple: true }),

	wsCustomFieldHidden: isHidden('[data-test-field-name="customFields.cust_1"]'),
	wsCustomFieldShown: isVisible('[data-test-field-name="customFields.cust_1"]'),
	nestedCustomFieldHidden: isHidden('[data-test-field-name="customFields.l1"]'),
	nestedCustomFieldShown: isVisible('[data-test-field-name="customFields.l1"]'),

	isFormValid: getter(function() {
		return this.validationFailedFields.length === 0;
	}),

	allFormFieldLabels: collection('.form-field[data-test-field-name] .form-field--label'),

	visibleRequiredFieldLabels: getter(function () {
		return this.allFormFieldLabels
			.filter((el) => el.isVisible)
			.map((el) => el.text)
			.filter((text) => text.includes('*'))
	}),

	allFormFieldErrors: collection('.form-field[data-test-field-name] .form-field--errors'),

	visibleRequiredFieldErrors: getter(function () {
		return this.allFormFieldErrors
			.filter((el) => el.isVisible)
			.map((el) => el.text)
			.filter((text) => text.includes('This field '))
	}),

	allTypesOfFields: getter(function () {
		const defaultFields = [this.hasRequestor, this.hasAddNewRequesterLink, this.hasSubject, this.hasSource, this.hasStatus, this.hasUrgency,
			this.hasImpact, this.hasPriority, this.hasGroup, this.hasAssignedTo, this.hasDepartment, this.hasDescription, this.hasCategory];

		const customFields = [this.hasCustomTextField, this.hasCustomTextAreaField, this.hasCustomCheckboxField, this.hasCustomNumberField,
			this.hasCustomDecimalField, this.hasCustomDateOnlyField, this.hasCustomDateTimeField, this.hasCustomNestedField, this.hasCustomDropdownField,
			this.hasCustomMultiSelectDropdownField, this.hasCustomSectionParentField1, this.hasCustomSectionParentField2];

		const additionalFields = [this.hasTags, this.hasAssociateAsset, this.hasAttachFiles, this.hasTemplates];

		return {
			default: defaultFields,
			custom: customFields,
			additional: additionalFields
		};
	}),

	lfMultiBoLazyPaginationDropdownOptions: collection(`${LF_MULTI_BO_LAZY_PAGINATION_FIELD} .ember-power-select-option`, {
		text: text()
	}),

	async openMultiselectPaginatedDropdown(fieldSelector) {
		await clickTrigger(fieldSelector);
	},

	lfMultiBoLazyPaginationHasOptionContaining(textFragment) {
		const options = this.lfMultiBoLazyPaginationDropdownOptions;
		for (let i = 0; i < options.length; i++) {
			if (options[i].text.includes(textFragment)) {
				return true;
			}
		}
		return false;
	}
});

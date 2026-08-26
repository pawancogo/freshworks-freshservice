import {
	clickable,
	create,
	isVisible,
	fillable,
	count,
	text,
	collection,
	triggerable,
	value,
	isHidden,
	hasClass,
	property,
	attribute
} from 'ember-cli-page-object';

//Add requested Item
let addReqItemBtn = '[data-test-id=add-item-btn]';
let editMenuItemBtn = '[data-test-id="req-item-1-options"] .btn';
let editMenuItemBtnList = '.req-item-more-dropdown .btn';
let itemQuantityInput = '.qty-btn-container input.inp-qty';
let itemAttachmentField = '.service-request-custom-fields-form .attach-files';
let editItemBtn = '[data-test-id="req-item-edit-btn"]';
let clearBtnInSearch = '.search-input-wrapper .search-clear';
let searchCatalogItemInput = '#search-catalog-items';
let adobeCard= '.catalog-item-card[data-test-id="item-30"]';
let placeAddItemRequestBtn = '[data-test-id="place-req"]';

//Requested Item list
let requestedItemCard = '[data-test-id^=requested-item-card]';
let noRequestedItemsEmptyState = '[data-test-id=noRequestedItemsEmptyState]';

//Requested Item Detail
let reqItemName = '[data-test-id=requested-item-card-3] [data-test-id=req-item-name]';
let reqItemQty = '[data-test-id=requested-item-card-3] [data-test-id=req-item-qty]';
let reqItemCost = '[data-test-id=requested-item-card-3] [data-test-id=req-item-cost]';
let reqItemLocation = '[data-test-id=requested-item-card-3] [data-test-id=req-item-location]';
let reqItemStage = '[data-test-id=requested-item-card-1] .req-stage-trigger'; 
let loanerReqItemStage = '[data-test-id=requested-item-card-3] .req-stage-trigger';
let reqItemFromDate = '[data-test-id=requested-item-card-3] [data-test-id=req-item-from-date]';
let reqItemToDate = '[data-test-id=requested-item-card-3] [data-test-id=req-item-to-date]';
//more info button
let reqItemMoreInfoBtnOfFirstRI = '[data-test-id=requested-item-card-1] [data-test-id=req-item-more-info-btn]';
let reqItemMoreInfoBtnOfLoanerRI = '[data-test-id=requested-item-card-3] [data-test-id=req-item-more-info-btn]';
let reqItemMoreInfoBtnOfCustomAttachmentItem = '[data-test-id=requested-item-card-15] [data-test-id=req-item-more-info-btn]';
let reqItemMoreInfoBtnOfAPermanentRI = '[data-test-id=requested-item-card-2] [data-test-id=req-item-more-info-btn]';
let reqItemMoreInfoDescription = '[data-test-id=requested-item-card-3] [data-test-id=more-info-description]';
let reqItemMoreInfoCustomFieldSection = '[data-test-id=requested-item-card-3] [data-test-id=req-item-more-info-custom-field-section]';
let reqItemMoreInfoCustomFieldValue = '[data-test-id="req-item-more-info-custom-field-section"] .cf-value';
let reqItemMoreInfoCustomFieldMultiValue = '[data-test-id="req-item-more-info-custom-field-section"] .cf-value span';
let fulfillButton = '[data-test-id=fulfill-button]'; 
let stageDropdownContent	= '[data-test-id=requested-item-card-1] .req-stage-content';
let stageDropdownContentChoices	= '[data-test-id=requested-item-card-1] .req-stage-content .basic-dropdown-item';
let loanerItemStageDropdownContentChoices	= '[data-test-id=requested-item-card-3] .req-stage-content .basic-dropdown-item';
let attachmentInput = 'input#attach_file';
let reqItemAttachment = '[data-test-id^=requested-item-card]'
let reqItemCancelBtn = '[data-test-id=sr-btn-cancel]';
// mkp app
const sendForEsignButton = '#send-for-esign';

export default create({
	//count
	noOfRequestedItems: count(requestedItemCard),
	noOfServiceItemsListed:	count('.catalog-item-card'),
	
	// text
	reqItemName: text(reqItemName),
	reqItemQty: text(reqItemQty),
	reqItemCost: text(reqItemCost),
	reqItemLocation: text(reqItemLocation),
	reqItemFromDate: text(reqItemFromDate),
	reqItemToDate: text(reqItemToDate),
	reqItemStageText: text(reqItemStage),
	reqItemToggleInfoTextOfLoanerRI: text(reqItemMoreInfoBtnOfLoanerRI),
	reqItemToggleInfoTextOfPermanentRI: text(reqItemMoreInfoBtnOfAPermanentRI),
	reqItemToggleInfoTextOfFirstRI: text(reqItemMoreInfoBtnOfFirstRI),
	reqItemMoreInfoCustomFieldValue: text(reqItemMoreInfoCustomFieldValue),
	noSIEmptyStateTitleText  : text('.catalog-items-empty > h2'),

	//click
	modalSubmit: clickable('[data-test-id="modal-submit"]'),
	cancelModalSubmitBtn: clickable('.form-button--submit'),
	reqItemMoreInfoBtnOfLoanerRI: clickable(reqItemMoreInfoBtnOfLoanerRI),
	reqItemMoreInfoBtnOfCustomAttachmentItem: clickable(reqItemMoreInfoBtnOfCustomAttachmentItem),
	reqItemMoreInfoBtnOfPermanentRI: clickable(reqItemMoreInfoBtnOfAPermanentRI),
	reqItemMoreInfoBtnOfFirstRI: clickable(reqItemMoreInfoBtnOfFirstRI),
	clickStageTrigger: clickable(reqItemStage),
	clickLoanerStageTrigger: clickable(loanerReqItemStage),
	clickAddReqItemBtn: clickable(addReqItemBtn),
	clickEditMenuBtn: clickable(editMenuItemBtn),
	editMenuBtnList: collection(editMenuItemBtnList, {
		select: clickable(this),
	}),
	menuOptions: collection('.req-item-more-dropdown', {
		isRegenerateVisible: isVisible('[data-test-id="req-item-gen-doc"]'),
		regenerate: clickable('[data-test-id="req-item-gen-doc"]'),
	}),
	fillItemQuantityValue: fillable(itemQuantityInput),
	isAttachmentFieldDisabled: attribute('aria-disabled', itemAttachmentField),
	clickEditBtn: clickable(editItemBtn),
	clearSearchBtnClickable: clickable(clearBtnInSearch),
	adobeCardClickable: clickable(adobeCard),
	placeAddItemRequestBtnClick: clickable(placeAddItemRequestBtn),
	reqItemCancelBtnClick: clickable(reqItemCancelBtn),
	clickGenerateDocument: clickable('[data-test-id="generate-view-document"]'),
	clickEditItemCancelBtn: clickable('.req-item-edit [data-test-id="modal-cancel"]'),

	//disable
	placeAddItemRequestBtnDisabled: attribute('disabled', placeAddItemRequestBtn),

	//visible
	noRequestedItemsEmptyState: isVisible(noRequestedItemsEmptyState),
	deleteReqItemModalExists: isVisible('.delete-requested-item-modal'),
	reqItemMoreInfoDescExists: isVisible(reqItemMoreInfoDescription),
	reqItemMoreInfoCustomFieldSectionExists: isVisible(reqItemMoreInfoCustomFieldSection),
	isReqItemStageVisible: isVisible(reqItemStage),
	stageDropdownContentVisible: isVisible(stageDropdownContent),
	cancellationModalVisible: isVisible('.req-stage-cancel-modal'),
	addReqItemSliderExists: isVisible('.add-req-item-modal'),
	clearSearchBtnVisible: isVisible(clearBtnInSearch),
	noSIEmptyStateVisible: isVisible('.catalog-items-empty h2'),
	otherResultsTitleVisible : isVisible('#other-results'),
	otherResultsListVisible  : isVisible('.list-catalog-items[data-test-id="other-results-list"]'),
	addReqItemBtnVisible: isVisible(addReqItemBtn),
	reqItemAttachmentsVisible: collection(reqItemAttachment, {
		reqItemAttachments: isVisible('[data-test-id=attached-file]')
	}),
	reqItemAttachmentVisible: isVisible('[data-test-id^=requested-item-card] [data-test-id=attached-file]'),
	isSendForEsignButtonVisible: isVisible(sendForEsignButton),

	isConfirmRegenDocumentModalVisible: isVisible('.regen-confirm-modal'),
	confirmRegenDocument: clickable('.regen-confirm-modal [data-test-id="modal-submit"]'),
	isGenerateDocumentModalVisible: isVisible('.gen-doc-modal'),
	clickUpdatePreviewDocument: clickable('.gen-doc-modal [data-test-id="preview-btn"]'),
	clickGenerateBtn: clickable('.gen-doc-modal [data-test-id="generate-btn"]'),
	clickSendToDropBox: clickable('.gen-doc-modal [data-test-id="send-dropbox-btn"] button'),
	clickSendDocument: clickable('.gen-doc-modal [data-test-id="send-doc-btn"]'),
	closeGenerateDocumentModal: clickable('.gen-doc-modal [data-test-id="ember-modal-close"]'),
	clickSendForEsignButton: clickable(sendForEsignButton),

	//Hidden
	clearSearchBtnHidden: isHidden(clearBtnInSearch),

	catalogSearchValue: value(searchCatalogItemInput),

	//fillable
	fillCancellationModalTextArea: fillable('[data-test-field-name="remarks"] textarea'),
	catalogSearchInput:	fillable(searchCatalogItemInput),

	//triggers
	catalogSearchkeyUp: triggerable('keyup', searchCatalogItemInput),
	addAttachment     : triggerable('change', attachmentInput),

	//Collection
	stageDropdownContentChoices: collection(stageDropdownContentChoices, {
		text: text('.stage-option-text')
	}),

	loanerItemStageDropdownContentChoices: collection(loanerItemStageDropdownContentChoices, {
		text: text('.stage-option-text')
	}),

	fulfillButtons: collection(fulfillButton, {
		isDisabled: hasClass('disabled')
	}),

	removeAttachment: collection('.service-request-custom-fields-form .attachment-list .list-file-item', {
		deleteFile: clickable('[data-test-id="delete-btn"]')
	}),

	reqItemMoreInfoCustomFieldMultiValue: collection(reqItemMoreInfoCustomFieldMultiValue, {
		text: text()
	}),

	//property
	isGenerateDocumentVisible: isVisible('[data-test-id="generate-view-document"]'),
	generateViewDocumentBtnDisabled: property('disabled', '[data-test-id="generate-view-document"]'),
	customFieldTitleTextInItemBlock: collection('[data-test-id="req-item-more-info-custom-field-section"] .cf-title', {
		labelText: text()
	}),
	viewMoreButtonVisibleInItemBlock: isVisible('[data-test-id="req-item-more-info-custom-field-section"] .view-more-toggle'),
	richTextContentInItemBlock: collection('[data-test-id="req-item-more-info-custom-field-section"] .custom-rich-text-view-more', {
		richTextValue: text('[data-test-id="rich-text-content"]'),
	}),
	editModalVisible: isVisible('.req-item-edit'),
	richTextFieldLabelsInModal: collection('.custom-rich-text-editor-field label', {
		labelText: text()
	}),
});

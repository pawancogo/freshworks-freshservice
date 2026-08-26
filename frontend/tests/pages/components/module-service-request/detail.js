import { create, property, count, triggerable, fillable, collection, isVisible,
	text, visitable, clickable, attribute, value, contains, blurrable } from 'ember-cli-page-object';

const SELECTORS = {
	ITEM_INFO : {
		TITLE      : '.item-info .title-normal',
		SHORT_DESC : '.item-info .short-desc',
		DESC       : 'article.desc-container',
		IMG        : '.item-primary-info .img-container img',
		COST       : '.item-info .cost',
		DELIVERY   : '.item-info .delivery'
	},
	QTY_INFO : {
		QTY_TITLE   : '[data-test-id="qty-heading"]',
		TABLE_BODY  : '[data-test-id="qty-tbody"] tr',
		MINUS_BTN   : '.btn.minus',
		PLUS_BTN    : '.btn.plus',
		INP_QTY     : '.inp-qty',
		PRICE       : '.td-price',
		TOTAL       : '.total-cost'
	},
	REQUESTER_INFO : {
		REQUESTER_FIELD           : '[data-test-field-name="email"]',
		REQUESTER_FIELD_TRIGGER   : '[data-test-field-name="email"] .ember-power-select-trigger',
		REQUESTER_FIELD_INPUT     : '[data-test-field-name="email"] input',
		ADD_CC_FIELD              : '[data-test-field-name="ccEmails"]',
		ADD_CC_FIELD_INPUT        : '[data-test-field-name="ccEmails"] input',
		ADD_CC_FIELD_CLEAR_BTN    : '[data-test-field-name="ccEmails"] .ember-power-select-multiple-remove-btn[data-selected-index="0"]',
		REQUEST_FOR_FIELD         : '[data-test-field-name="requestedFor"]',
		REQUEST_FOR_FIELD_TRIGGER : '[data-test-field-name="requestedFor"] .ember-power-select-trigger',
		REQUEST_FOR_FIELD_INPUT   : '[data-test-field-name="requestedFor"] input',
		BTN_ADD_CC                : '#add-cc-btn',
		CHK_REQ_FOR               : '[name="service-request[showRequestFor]"]',
		REQUESTER_FIELD_SELECTED  : '[data-test-field-name="email"] .ember-basic-dropdown',
		ADD_NEW_REQ_MODAL         : '.add-new-requester-modal',
		ERR_REQUESTED_FOR         : '[data-test-field-name="requestedFor"] .form-field--errors',
	},
	LOANER_ITEM_FIELDS : {
		LOCATION_FIELD 			: '[data-test-field-name="locationId"]',
		FROM_DATE_FIELD 		: '[data-test-field-name="fromDate"]',
		TO_DATE_FIELD 			: '[data-test-field-name="toDate"]',
		ALTERNATE_SLOT_BTN 	: '[data-test-id="alternate-slots"]',
		SLOTS_STATUS				: '[data-test-id="slots-status"]'
	},
	ATTACHMENT : {
		LIST_ITEM     : '.attachment-list .list-file-item',
		INPUT         : 'input#attach_file',
		DELETE        : '.delete-file',
		ERROR_MESSAGE : '.attach-files .field-required-error',
		CHILD_INPUT   : '[data-test-id=child-items-container] .attach-files-btn',
		ATTACHED_FILE_DELETE_BTN: '.attachment-list .delete-file',
		ATTACHED_FILE: '[data-test-id=child-items-container] [data-test-id=attached-file]',
		DROPBOX		: '[data-test-id="dropbox-integration"]'

	},
	ADDITIONAL_ITEMS : {
		SECTION         : '.additional-items-title',
		LIST_CONTAINER  : '[data-test-id="child-items-container"]',
		ITEM_CONTAINER  : '.accordion-item',
		HIDDEN_ITEM_CONTAINER  : '.accordion-item.hide',
		TITLE           : '[data-test-id="item-title"]',
		BUTTON          : 'button.accordion-trigger',
		PRICE           : '[data-test-id="item-price"]',
		IMAGE           : '.accordion-trigger img',
		INP_CHK         : '.chk-child-item',
		PANEL           : '.accordion-panel',
		FORM            : '.service-request-custom-fields-form',
		BTN_VIEW_MORE   : '#btn-child-items-more',
		MANDATORY_ERROR : '[data-test-id="mandatory-child-error"]',
		SEARCH_TEXT_BOX : '#search-child-items',
		BTN_CLEAR       : '#clear-items-search',
		BTN_SELECTED    : '#btn-show-selected',
		FIELDS          : '[data-test-field-name].form-field'
	},
	WORKSPACE_FIELD: {
		CONTAINER: '[data-test-id="workspace-select-field"]',
		LABEL: '[data-test-id="workspace-select-field"] .form-field--label',
		TRIGGER: '[data-test-id="workspace-select-field"] .ember-power-select-trigger',
		PLACEHOLDER: '[data-test-id="workspace-select-field"] .ember-power-select-placeholder',
		SELECTED_ITEM: '[data-test-id="workspace-select-field"] .ember-power-select-selected-item',
		OPTIONS: '[data-test-id="workspace-select-field"] .ember-power-select-option',
		SEARCH_TEXT_BOX: '[data-test-id="workspace-select-field"] input',
		ERROR_MESSAGE: '[data-test-id="workspace-select-field"] .form-field--errors',
		ERROR_CLASS: '[data-test-id="workspace-select-field"].form-field--has-errors'
	},
	BTN_PLACE_REQ        : 'button[data-test-id="place-req"]',
	TICKET_FIELDS:      {
		DESCRIPTION: '.description-field'
	}
}

export default create({
	visitAllVisibleItem        : visitable('/catalog/request-items/10'),
	visitAllHiddenItem         : visitable('/catalog/request-items/30'),
	visitLoanerItem            : visitable('/catalog/request-items/87'),
	visitAttachmentMandateItem : visitable('/catalog/request-items/19'),
	visitOfficeDesktop         : visitable('/catalog/request-items/1'),
	itemInfo : {
		title           : text(SELECTORS.ITEM_INFO.TITLE),
		shortDesc       : text(SELECTORS.ITEM_INFO.SHORT_DESC),
		descText        : text(SELECTORS.ITEM_INFO.DESC),
		imgHref         : attribute('src', SELECTORS.ITEM_INFO.IMG),
		costVisible     : isVisible(SELECTORS.ITEM_INFO.COST),
		deliveryVisible : isVisible(SELECTORS.ITEM_INFO.DELIVERY),
		costText        : text(SELECTORS.ITEM_INFO.COST),
		deliveryText    : contains(SELECTORS.ITEM_INFO.DELIVERY)
	},
	qtyInfo : {
		qtyTitle          : text(SELECTORS.QTY_INFO.QTY_TITLE),
		tableBody         : collection(SELECTORS.QTY_INFO.TABLE_BODY, {
			minusBtnVisible   : isVisible(SELECTORS.QTY_INFO.MINUS_BTN),
			minusBtnDisabled  : attribute('disabled', SELECTORS.QTY_INFO.MINUS_BTN),
			plusBtnVisible    : isVisible(SELECTORS.QTY_INFO.PLUS_BTN),
			inpQtyVisible     : isVisible(SELECTORS.QTY_INFO.INP_QTY),
			fillQty           : fillable(SELECTORS.QTY_INFO.INP_QTY),
			blurQty           : blurrable(SELECTORS.QTY_INFO.INP_QTY),
			priceText         : text(SELECTORS.QTY_INFO.PRICE),
			minusBtnClickable : clickable(SELECTORS.QTY_INFO.MINUS_BTN),
			plusBtnClickable  : clickable(SELECTORS.QTY_INFO.PLUS_BTN),
			qtyValue          : value(SELECTORS.QTY_INFO.INP_QTY)
		}),
		totalCostVisible  : isVisible(SELECTORS.QTY_INFO.TOTAL),
		totalCostText     : text(SELECTORS.QTY_INFO.TOTAL)
	},
	reqInfo : {
		reqFieldVisible       : isVisible(SELECTORS.REQUESTER_INFO.REQUESTER_FIELD),
		reqFieldValue         : text(SELECTORS.REQUESTER_INFO.REQUESTER_FIELD_SELECTED),
		clickReqField         : clickable(SELECTORS.REQUESTER_INFO.REQUESTER_FIELD_TRIGGER),
		fillReqField          : fillable(SELECTORS.REQUESTER_INFO.REQUESTER_FIELD_INPUT),
		addCCVisible          : isVisible(SELECTORS.REQUESTER_INFO.ADD_CC_FIELD),
		clickBtnAddCC         : clickable(SELECTORS.REQUESTER_INFO.BTN_ADD_CC),
		CcBtnText             : text(SELECTORS.REQUESTER_INFO.BTN_ADD_CC),
		fillAddCC             : fillable(SELECTORS.REQUESTER_INFO.ADD_CC_FIELD_INPUT),
		clearAddCC            : clickable(SELECTORS.REQUESTER_INFO.ADD_CC_FIELD_CLEAR_BTN),
		reqForCheckboxVisible : isVisible(SELECTORS.REQUESTER_INFO.CHK_REQ_FOR),
		reqForCheckboxChecked : property('checked', SELECTORS.REQUESTER_INFO.CHK_REQ_FOR),
		clickReqForCheckbox   : clickable(SELECTORS.REQUESTER_INFO.CHK_REQ_FOR),
		reqForFieldVisible    : isVisible(SELECTORS.REQUESTER_INFO.REQUEST_FOR_FIELD),
		clickReqForField      : clickable(SELECTORS.REQUESTER_INFO.REQUEST_FOR_FIELD_TRIGGER),
		fillReqForField       : fillable(SELECTORS.REQUESTER_INFO.REQUEST_FOR_FIELD_INPUT)
	},
	ticketInfo:      {
		descriptionVisible    : isVisible(SELECTORS.TICKET_FIELDS.DESCRIPTION)
	},
	loanerFields : {
		locationFieldIsVisible 		:	isVisible(SELECTORS.LOANER_ITEM_FIELDS.LOCATION_FIELD),
		fromDateFieldIsVisible 		:	isVisible(SELECTORS.LOANER_ITEM_FIELDS.FROM_DATE_FIELD),
		toDateFieldIsVisible 			:	isVisible(SELECTORS.LOANER_ITEM_FIELDS.TO_DATE_FIELD),
		alternateSlotBtnIsVisible	:	isVisible(SELECTORS.LOANER_ITEM_FIELDS.ALTERNATE_SLOT_BTN),
		slotsStatusIsVisible			: isVisible(SELECTORS.LOANER_ITEM_FIELDS.SLOTS_STATUS),
		fromDateFieldText 				:	text(SELECTORS.LOANER_ITEM_FIELDS.FROM_DATE_FIELD),
		toDateFieldIText 					:	text(SELECTORS.LOANER_ITEM_FIELDS.TO_DATE_FIELD),
		slotsStatusText						: text(SELECTORS.LOANER_ITEM_FIELDS.SLOTS_STATUS)
	},
	addAttachment     : triggerable('change',SELECTORS.ATTACHMENT.INPUT),
	removeAttachment  : collection(SELECTORS.ATTACHMENT.LIST_ITEM, {
		deleteFile : clickable(SELECTORS.ATTACHMENT.DELETE)
	}),
	attachmentVisible : isVisible(SELECTORS.ATTACHMENT.LIST_ITEM),
	placeReq          : clickable(SELECTORS.BTN_PLACE_REQ),
	placeReqDisabled  : attribute('disabled', SELECTORS.BTN_PLACE_REQ),
	errors : {
		reqForErrorVisible : isVisible(SELECTORS.REQUESTER_INFO.ERR_REQUESTED_FOR),
		attachment         : isVisible(SELECTORS.ATTACHMENT.ERROR_MESSAGE)
	},
	dropboxAttachment: clickable(SELECTORS.ATTACHMENT.DROPBOX),
	additionalItems : {
		sectionVisible      : isVisible(SELECTORS.ADDITIONAL_ITEMS.SECTION),
		containerVisible      : isVisible(SELECTORS.ADDITIONAL_ITEMS.LIST_CONTAINER),
		btnViewMoreVisible    : isVisible(SELECTORS.ADDITIONAL_ITEMS.BTN_VIEW_MORE),
		clickViewMore         : clickable(SELECTORS.ADDITIONAL_ITEMS.BTN_VIEW_MORE),
		mandatoryErrorVisible : isVisible(SELECTORS.ADDITIONAL_ITEMS.MANDATORY_ERROR),
		items                 : collection(SELECTORS.ADDITIONAL_ITEMS.ITEM_CONTAINER, {
			imgVisible       : isVisible(SELECTORS.ADDITIONAL_ITEMS.IMAGE),
			checkBoxVisible  : isVisible(SELECTORS.ADDITIONAL_ITEMS.INP_CHK),
			isChecked        : property('checked', SELECTORS.ADDITIONAL_ITEMS.INP_CHK),
			checkBoxDisabled : attribute('disabled', SELECTORS.ADDITIONAL_ITEMS.INP_CHK),
			selectItem       : clickable(SELECTORS.ADDITIONAL_ITEMS.INP_CHK),
			titleText        : text(SELECTORS.ADDITIONAL_ITEMS.TITLE),
			toggleAccordion  : clickable(SELECTORS.ADDITIONAL_ITEMS.BUTTON),
			panelVisible     : isVisible(SELECTORS.ADDITIONAL_ITEMS.PANEL),
			priceVisible     : isVisible(SELECTORS.ADDITIONAL_ITEMS.PRICE),
			customFields     : collection(SELECTORS.ADDITIONAL_ITEMS.FIELDS)
		}),
		hiddenItems       : collection(SELECTORS.ADDITIONAL_ITEMS.HIDDEN_ITEM_CONTAINER),
		search               : {
			textBoxVisible          : isVisible(SELECTORS.ADDITIONAL_ITEMS.SEARCH_TEXT_BOX),
			textBoxValue            : value(SELECTORS.ADDITIONAL_ITEMS.SEARCH_TEXT_BOX),
			fillSearch              : fillable(SELECTORS.ADDITIONAL_ITEMS.SEARCH_TEXT_BOX),
			keyUp                   : triggerable('keyup', SELECTORS.ADDITIONAL_ITEMS.SEARCH_TEXT_BOX),
			clearBtnVisible         : isVisible(SELECTORS.ADDITIONAL_ITEMS.BTN_CLEAR),
			clickBtnClear           : clickable(SELECTORS.ADDITIONAL_ITEMS.BTN_CLEAR),
			btnSelectedItemsVisible : isVisible(SELECTORS.ADDITIONAL_ITEMS.BTN_SELECTED),
			clickBtnSelectedItems   : clickable(SELECTORS.ADDITIONAL_ITEMS.BTN_SELECTED)
		},
		addChildAttachment     : triggerable('change',SELECTORS.ATTACHMENT.CHILD_INPUT),
		triggerDeleteAttachment: clickable(SELECTORS.ATTACHMENT.ATTACHED_FILE_DELETE_BTN),
		attachmentsCount: count(SELECTORS.ATTACHMENT.ATTACHED_FILE)
	},
	workspaceField: {
		isVisible: isVisible(SELECTORS.WORKSPACE_FIELD.CONTAINER),
		label: {
			text: text(SELECTORS.WORKSPACE_FIELD.LABEL),
			isVisible: isVisible(SELECTORS.WORKSPACE_FIELD.LABEL)
		},
		fillSearch: fillable(SELECTORS.WORKSPACE_FIELD.SEARCH_TEXT_BOX),
		placeholder: {
			text: text(SELECTORS.WORKSPACE_FIELD.PLACEHOLDER),
			isVisible: isVisible(SELECTORS.WORKSPACE_FIELD.PLACEHOLDER)
		},
		trigger: {
			click: clickable(SELECTORS.WORKSPACE_FIELD.TRIGGER),
			isVisible: isVisible(SELECTORS.WORKSPACE_FIELD.TRIGGER)
		},
		selectedItem: {
			text: text(SELECTORS.WORKSPACE_FIELD.SELECTED_ITEM),
			isVisible: isVisible(SELECTORS.WORKSPACE_FIELD.SELECTED_ITEM)
		},
		options: collection(SELECTORS.WORKSPACE_FIELD.OPTIONS, {
			text: text(),
			click: clickable(),
			isVisible: isVisible()
		}),
		errorMessage: {
			text: text(SELECTORS.WORKSPACE_FIELD.ERROR_MESSAGE),
			isVisible: isVisible(SELECTORS.WORKSPACE_FIELD.ERROR_MESSAGE)
		},
		hasError: isVisible(SELECTORS.WORKSPACE_FIELD.ERROR_CLASS),
		openDropdown: clickable(SELECTORS.WORKSPACE_FIELD.TRIGGER),
		locationField: {
			scope: '[data-test-field-name="sr_location_lookup"]',
			
		}
	}
});

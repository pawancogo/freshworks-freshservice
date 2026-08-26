import { clickable, create, isVisible, collection, fillable, text, count, value, hasClass, attribute} from 'ember-cli-page-object';

const selectors = {
	triggerTab: '[data-test-id=triggers]',
	triggerPane: '.associated-trigger-list-container',
	accordianTriggerPane: '.module-trigger-accordian-list',
	nameInput: '[name="survey-trigger[name]"]',
	descriptionInput: '[name="survey-trigger[description]"]',
	addTriggerBtn: '.empty-state-add-trigger-btn',
	addTriggerBtnAtTop: '.new-survey-trigger-btn',
	associateSurveyLink: '.survey-associate-link',
	addSurveyBtn: '[data-test-id=associate-survey-button]',
	surveySearchInput: '.survey-search-input',
	basicsNextButton: '[data-test-id=basics-tab-button]',
	configNextButton: '[data-test-id=configuration-next-button]',
	saveButton: '[data-test-id=channel-finish-button]',
	surveyCard: '[data-test-id=survey-card]',
	deleteSurveyBtn: '[data-test-id=survey-delete-btn]',
	toggleAutoAddInput: '#trigger-survey',
	toggleManuallyAddInput: '#manually-add-survey',
	addCondition: '.advanced-filter-conditions .btn-add-condition',
	conditionKeyDD: '[data-test-id=key-dropdown] .ember-power-select-option',
	conditionOperatorDD: '[data-test-id=condition-dropdown] .ember-power-select-option',
	addConditionText: '.advanced-filter-conditions .text-field input',
	closeSideModal: '.new-survey-trigger-modal [data-test-id=ember-modal-close]',
	sideModal: '.new-survey-trigger-modal',
	unsavedDialog: '.new-survey-trigger-modal .inline-box-content',
	unsavedDialogCancelBtn: '.new-survey-trigger-modal [data-test-id=unsave-popup-cancel]',
	unsavedDialogProceedBtn: '.new-survey-trigger-modal [data-test-id=unsave-popup-proceed]',
	configBackButton: '[data-test-id=configuration-back-button]',
	channelBackButton: '[data-test-id=channel-back-button]',
	navTriggerBtn: '.new-trigger-btn',
	triggerType: '.radio-field-with-description-input',
	repeatConfiguration: '.trigger-repeat-configuration',
	weekDayList: '.week-day-list',
	weekDayCollectionItem: '.week-day-list .day-item',
	intervalInput: '.repeat-interval-field input',
	previewBtn: '.preview-btn',
	occurenceInput: '.repeat-end-date-occurance-input',
	repeatEndErrorSection: '.repeat-end-timing-section.incomplete-field',
	triggerListContainer: '.associated-trigger-list-container',
	triggerItem: '.trigger-list-item',
	deleteModalCancel: '.delete-modal [data-test-id="modal-cancel"]',
	deleteModalConfirm: '.delete-modal [data-test-id="modal-submit"]',
	deleteModal: '.delete-modal',

	reminderCb: '.reminder-row #enable_reminder_settings',
	reminderInput: '.reminder-row .reminder-day-input',
	addReminderBtn: '.add-reminder-link',
	regulateCb: '.matching_ticket .ember-checkbox ',
	regulateCountInput: '.matching_ticket .regulate-count-input',
	regulateExpiryInput: '.reset-survey .regulate-expiry-input',
	disableSurveyLink: '.disable-survey-link  .ember-checkbox',
	disableSurveyLinkInput: '.disable-survey-link .survey-expiry-input',

	reminderSectionError: '.add-reminder-section .form-field-required-error',
	regulateSectionError: '.survey-regulation .form-field-required-error',
	addReminderSection: '.add-reminder-section .reminder-row',
	triggerSearchBar: '[data-test-id="trigger-search-bar"]',
	toggleFilter: '.view-query-form-trigger',
	filterSave: '.module-view-query-form-submit',
	resetBtn: '#view-query-form-reset',
	emptyStatePage: '.trigger-empty-state-wrapper',
	emptyStateAccordianWise: '.no-trigger-container',
	emptyStateMsg: '.no-trigger-container .empty-message',
	reorderBtn: '.trigger-accordian-wrapper .reorder-btn',
	reorderTriggerList: '.trigger-reorder-list',
	reorderSearchInput: '.trigger-item-card-details .status-search-input',
	reorderTriggerCardList: '.trigger-item-card-details',
	reorderSaveBtn: '.reorder-action-buttons .btn-primary',
	configurationDisabled: '.trigger-configuration-section.disable-trigger-modal',
	triggerNextPage: '.trigger-ws-accordion [data-test-id="pageNavNext"]',
	channelListCards: '.channel-tab-items .tabs__item-container',
	contentPlaceholder: '.content-placeholder-input',
	buttonTextPlaceholder: '.button-placeholder-input',
	teamsUpgradeBanner: '.teams-upgrade-alert-banner',
	ruleAutocompleteInput: '[data-test-field-name="fieldVal"]',
	mspAutocompleteOption: '.survey-trigger-option',
	mspAutocompleteSelected: '.survey-autocomplete-selected',
	mspAutocompleteSelectedDeactivatedClient: '.survey-autocomplete-deactivated',
	autocompleteSelectedOption: '.autocomplete-field.select-entityType ul.ember-power-select-multiple-options li',
	multiselectInput: '.ember-power-select-trigger-multiple-input'
};
export default create({
	triggerTabIsVisible: isVisible(selectors.triggerTab),
	triggerPaneIsVisible: isVisible(selectors.triggerPane),
	accordianTriggerPaneIsVisible: isVisible(selectors.accordianTriggerPane),

	clickTriggerTab: clickable(selectors.triggerTab),
	clickAddTriggerBtnAtTop: clickable(selectors.addTriggerBtnAtTop),
	fillNameInput: fillable(selectors.nameInput),
	fillDescriptionInput: fillable(selectors.descriptionInput),
	clickAddTriggerButton: clickable(selectors.addTriggerBtn),
	clickAssociateSurveyLink: clickable(selectors.associateSurveyLink),
	surveyListCard: collection('.survey-list-card', {
		click: clickable()
	}),
	autocompleteSelectedOptionCount: count(selectors.autocompleteSelectedOption),
	clickMultiselectInput: clickable(selectors.multiselectInput),
	clickAddSurveyBtn: clickable(selectors.addSurveyBtn),
	fillSurveySearchInput: fillable(selectors.surveySearchInput),
	clickBasicsNextButton: clickable(selectors.basicsNextButton),
	clickConfigNextButton: clickable(selectors.configNextButton),
	clickSaveButton: clickable(selectors.saveButton),
	surveyCardVisible: isVisible(selectors.surveyCard),
	clickDeleteSurveyBtn: clickable(selectors.deleteSurveyBtn),
	clickAddCondition: clickable(selectors.addCondition),
	clickConditionKeyDD: collection(selectors.conditionKeyDD, {
		text: text(),
		click: clickable()
	}),
	clickConditionOperatorDD: collection(selectors.conditionOperatorDD, {
		click: clickable()
	}),
	mspAutocompleteOption: collection(selectors.mspAutocompleteOption, {
		click: clickable(),
		text: text(),
	}),
	mspAutocompleteSelected: collection(selectors.mspAutocompleteSelected, {
		click: clickable(),
		text: text(),
		isDisabled: hasClass('survey-autocomplete-deactivated')
	}),
	fillConditionText: fillable(selectors.addConditionText),
	selectOptionByText(textToSelect) {
		return this.clickConditionKeyDD.toArray().find((item) => {
			return item.text === textToSelect;
		}).click();
	},
	clickTriggerTypeRadioBtn: collection(selectors.triggerType, {
		click: clickable()
	}),
	isSideModalVisible: isVisible(selectors.sideModal),
	clickCloseSideModal: clickable(selectors.closeSideModal),
	isUnsavedDialogVisible: isVisible(selectors.unsavedDialog),
	repeatConfigVisble: isVisible(selectors.repeatConfiguration),
	clickUsavedCancelBtn: clickable(selectors.unsavedDialogCancelBtn),
	clickUnsavedDialogProceedBtn: clickable(selectors.unsavedDialogProceedBtn),
	clickConfigBackButton: clickable(selectors.configBackButton),
	clickChannelBackButton: clickable(selectors.channelBackButton),
	clickNavTriggerBtn: clickable(selectors.navTriggerBtn),
	weekDayListVisible: isVisible(selectors.weekDayList),
	clickWeekDayBtn: collection(selectors.weekDayCollectionItem, {
		click: clickable()
	}),
	fillIntervalInput: fillable(selectors.intervalInput),
	fillOccurenceInput: fillable(selectors.occurenceInput),
	clickPreviewBtn: clickable(selectors.previewBtn),
	endFieldValidationErrorVisible: isVisible(selectors.repeatEndErrorSection),
	triggerListView: isVisible(selectors.triggerListContainer),
	triggerTypeCount: count(selectors.triggerType),
	triggerItemCount: count(selectors.triggerItem),
	triggerItems: collection(selectors.triggerItem, {
		toggleClick: clickable('.trigger-active-state-toggle input'),
		deleteBtn: clickable('.delete-btn-item'),
		triggerNameLink: clickable('.trigger-name .btn-link')
	}),
	clickDeleteCancelBtn: clickable(selectors.deleteModalCancel),
	clickDeleteSubmitBtn: clickable(selectors.deleteModalConfirm),
	deleteModalVisible: isVisible(selectors.deleteModal),
	transactionalEventDDVisible: isVisible('.trigger-event-change-field '),
	clickManuallyAddInput: clickable(selectors.toggleManuallyAddInput),
	clickAutoAddInput: clickable(selectors.toggleAutoAddInput),

	clickReminderCb: clickable(selectors.reminderCb),
	fillReminderInput: fillable(selectors.reminderInput),
	clickAddReminderBtn: clickable(selectors.addReminderBtn),
	clickRegulateCb: clickable(selectors.regulateCb),
	fillRegulateCountInput: fillable(selectors.regulateCountInput),
	fillRegulateExpiryInput: fillable(selectors.regulateExpiryInput),
	clickDisableSurveyLink: clickable(selectors.disableSurveyLink),
	fillDisableSurveyLinkInput: fillable(selectors.disableSurveyLinkInput),

	reminderInputVal: collection(selectors.reminderInput, {
		value: value(),
		fill: fillable()
	}),

	reminderSectionError: collection(selectors.reminderSectionError, {
		isVisible: isVisible()
	}),
	regulateSectionErrorVisible: isVisible(selectors.regulateSectionError),

	regulateCountInputVal: value(selectors.regulateCountInput),
	disableSurveyLinkInputVal: value(selectors.disableSurveyLinkInput),
	addReminderSectionVisible: isVisible(selectors.addReminderSection),

	fillTriggerSearchBar: fillable(selectors.triggerSearchBar),
	clickToggleFilter: clickable(selectors.toggleFilter),
	clickFilterSave: clickable(selectors.filterSave),
	clickResetBtn: clickable(selectors.resetBtn),
	emptyStatePageVisible: isVisible(selectors.emptyStatePage),
	emptyStateAccordianWiseVisible: isVisible(selectors.emptyStateAccordianWise),
	emptyStateMsgText: text(selectors.emptyStateMsg),
	clickReorderBtn: clickable(selectors.reorderBtn),
	reorderListTriggerIsVisble: isVisible(selectors.reorderTriggerList),
	fillReorderSearchInput: fillable(selectors.reorderSearchInput),
	reorderTriggerCardList: collection(selectors.reorderTriggerCardList, {
		triggerName: text('.trigger-name')
	}),
	clickReorderSaveBtn: clickable(selectors.reorderSaveBtn),
	configurationDisabledVisible: isVisible(selectors.configurationDisabled),
	goToNextPage: clickable(selectors.triggerNextPage),
	channelListCardsCollection: collection(selectors.channelListCards, {
		tabCbClick: clickable('.tabs__checkbox'),
		tabClick: clickable('.tabs__item__nav')
	}),
	fillContentPlaceholder: fillable(selectors.contentPlaceholder),
	fillButtonTextPlaceholder: fillable(selectors.buttonTextPlaceholder),
	hasInCompleteFieldClassOnPlaceholder: hasClass('incomplete-field', selectors.contentPlaceholder),
	saveBtnDisabled: attribute('disabled', selectors.saveButton),
	contentPlaceholderValue: value(selectors.contentPlaceholder),
	buttonTextPlaceholderValue: value(selectors.buttonTextPlaceholder),
	upgradeBannerVisible: isVisible(selectors.teamsUpgradeBanner)
});

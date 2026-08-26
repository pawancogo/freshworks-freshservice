import {
	create,
	text,
	isVisible,
	clickable,
	triggerable,
	attribute
} from 'ember-cli-page-object';

const importSlider = '.collab-import-slider';
const importNewVersionAdmin = '[data-test-id="im-new-version-admin"]';
const importNewVersionUser = '[data-test-id="im-new-version-user"]';
const importAccessDenied = '[data-test-id="im-access-denied"]';
const noMessages = '[data-test-id="im-no-messages"]';
const threadReplies = '.msg-list';
const conversationSummaryBtn = '[data-test-id="im-conv-summary"]';
const entireConversationBtn = '[data-test-id="im-entire-conv"]';
const importSliderHeading = '.import-slider-heading';
const cancelimportSliderBtn = '[data-test-id="modal-cancel"]';
const addNoteSliderBtn = '[data-test-id="add-import-note"]'
const backBtn = '[data-test-id="im-back-btn"]';
const chooseNoteType = '[data-test-field-name="change-note-type"] .note-type-dropdown';
const selectedNoteType = '[data-test-field-name="change-note-type"] .note-type-dropdown .note-type-label';
const addToChannelCheckBox = '[data-test-field-name="add-to-channel"] input';
const noteEditor = '.froala-editor-container .fr-element';

export default create({
	isImportSliderVisible: isVisible(importSlider),
	importNewVersionAdminContent: text(importNewVersionAdmin),
	importNewVersionUserContent: text(importNewVersionUser),
	importAccessDenied: text(importAccessDenied),
	noThreadRepliesContent: text(noMessages),
	threadRepliesId: attribute('data-test-id', threadReplies),
	clickConversationSummaryBtn: clickable(conversationSummaryBtn),
	clickEntireConversationBtn: clickable(entireConversationBtn),
	importSliderHeadingText: text(importSliderHeading),
	clickCancelimportSliderBtn: clickable(cancelimportSliderBtn),
	clickAddNoteSliderBtn: clickable(addNoteSliderBtn),
	clickBackBtn: clickable(backBtn),
	chooseNoteType,
	selectedNoteType: text(selectedNoteType),
	triggeraddToChannelCheckBox: triggerable('change', addToChannelCheckBox),
	noteEditorText: text(noteEditor),
})

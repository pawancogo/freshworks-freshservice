import {
	create,
	count,
	isVisible,
	clickable,
	collection,
	text,
	triggerable
} from 'ember-cli-page-object';

const collabChannel = ".active-collab:not([data-test-id='active-meeting-list'])";
const showMoreBtn = "[data-test-id='show-more-btn']";
const startNewBtn = "[data-test-id='collab-start-new']";
const widgetSlider = ".collab-widget-slider";
const seviceBotUpgrade = ".service-bot-banner";
const authError = '[data-test-id="authorisation-error"]';
const activeMeetingLists = '[data-test-id="active-meeting-list"]';
const meetingMoreMenubtn = '[data-test-id="more-menu-active-meeting"]';
const meetingRemoveMenuBtn = '[data-test-id="rm-active-meeting"]';
const threadMoreMenuBtn = '[data-test-id="th-0-more-menu-btn"]';
const threadRemoveMenuBtn = '[data-test-id="th-0-remove-menu-btn"]';
const removeThreadPopupModalBody = '.ember-modal-dialog.remove-collab-confirm-modal [data-test-id="ui-modal-body"]';
const modalSubmitBtn = '.remove-collab-confirm-modal [data-test-id="modal-submit"]';
const modalCancelBtn = '.remove-collab-confirm-modal [data-test-id="modal-cancel"]';
const importConversation = '[data-test-id="collab-import-conv"]';

export default create({
	listCount: count(collabChannel),
	clickShowMore: clickable(showMoreBtn),
	collabChannel: collection(collabChannel, {
		membersText: text('.channel-members')
	}),
	startNewVisible: isVisible(startNewBtn),
	clickStartNew: clickable(startNewBtn),
	isSliderVisible: isVisible(widgetSlider),
	serviceBotMsg: text(seviceBotUpgrade),
	isAuthErrorVisible: isVisible(authError),
	isActiveMeetingListsVisible: isVisible(activeMeetingLists),
	hoverMoreMenuBtn: triggerable('mouseenter', meetingMoreMenubtn),
	clickRemoveMenuBtn: clickable(meetingRemoveMenuBtn),
	hoverThreadMoreMenuBtn: triggerable('mouseenter', threadMoreMenuBtn),
	clickThreadRemoveMenuBtn: clickable(threadRemoveMenuBtn),
	threadRemoveMenuBtnVisible: isVisible(threadRemoveMenuBtn),
	isRemoveThreadModalVisible: isVisible(removeThreadPopupModalBody),
	clickModalSubmitBtn: clickable(modalSubmitBtn),
	clickModalCancelBtn: clickable(modalCancelBtn),
	clickImportConversation: clickable(importConversation),
	importConversationVisible: isVisible(importConversation),
	isVisiblethreadMoreMenuBtn: isVisible(threadMoreMenuBtn),
	isVisiblethreadRemoveMenuBtn: isVisible(threadRemoveMenuBtn)
});

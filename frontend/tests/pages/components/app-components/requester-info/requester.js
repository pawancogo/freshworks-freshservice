import {
	create,
	clickable,
	isHidden,
	isVisible,
	count,
	collection,
	value,
	text,
	hasClass
} from 'ember-cli-page-object';

let requesterDetails = '[data-test-id=test-requester-details]';
let chevron = '[data-test-id=chevron-clickable]'
let recentTickets = '[data-test-id=test-recent-tickets]'
let recentTicketsModal = '[data-test-id=test-recent-modal]'
let recentTicketItem = '[data-test-id=test-recent-container:first]'
let recentTicketItemLink = '[data-test-id=test-recent-ticket-link:first]'
let viewMore = '[data-test-id="test-view-more"]';
let skypeBtn = '[data-test-id=test-requester-details] .skype-icon';
const crmSwitchDropdown = '[data-test-id="crm-app-switch-dropdown"]';
let office365Block = '[data-test-field-name=office-365]';
let scheduleMeetingLink = '[data-test-field-name=office-365] .schedule-meeting-link';
let officeCalendarModal = '.office-calendar-modal';
let scheduledDateField = '[data-test-field-name=scheduleDate]';
let scheduledDateFieldValue = '[data-test-field-name=scheduleDate] input';
let startTimeFieldValue = '[data-test-id=start-time-field] .ember-power-select-selected-item ';
let endTimeFieldValue = '[data-test-id=end-time-field] .ember-power-select-selected-item ';

let startTimeField = '[data-test-id=start-time-field]';
let endTimeField = '[data-test-id=end-time-field]';
let meetingSlot = '.best-times-box-item';
let scheduleBtn = '[data-test-id=modal-submit]';
let meetingScheduledLink = '.meeting-scheduled a';
let meetingScheduledDate = '.meeting-scheduled [data-test-field-name=meeting-date]';
let meetingScheduledTime = '.meeting-scheduled [data-test-field-name=meeting-time]';


let sfbBtn =  '.skype-btn';
let sfbContainer ='#sfb-conversation-container .swx';
let chatReqName = '#sfb-conversation-container .chat-header .req-name';
let sfbMinBtn = '#sfb-conversation-container .chat-header [data-test-field-name=sfb-minimize-btn]';
let sfbCloseBtn = '#sfb-conversation-container .chat-header [data-test-field-name=sfb-close-btn]';
let skypeModal = '.skype-modal';

let office365MeetingFormBtn = '[data-test-field-name=O365-schedule-meeting-with-requester-btn]';

export default create({

  // visible
	isDetailsHidden: isHidden(requesterDetails),
	isSkypeBtnVisible: isVisible(skypeBtn),
	isCrmSwitchDropdownVisible: isVisible(crmSwitchDropdown),
	isCrmSectionVisible: isVisible('[data-test-id="crm-details"]'),
	isSalesforceVisible: isVisible('[data-requester-type="salesforce"]'),
	isSalesforceViewMoreHidden: isVisible('.salesforce-view-more-0.is-closed'),
	isOffice365BlockVisible: isVisible(office365Block),
	isOfficeCalendarModal: isVisible(officeCalendarModal),
	isDateFieldVisible: isVisible(scheduledDateField),
	isStartTimeFieldVisible: isVisible(startTimeField),
	isEndTimeFieldVisible: isVisible(endTimeField),
	isMeetingSlotVisible: isVisible(meetingSlot),
	isMeetingScheduledLinkVisible: isVisible(meetingScheduledLink),
	isSfbBtnVisible: isVisible(sfbBtn),
	isSfbContainerVisible: isVisible(sfbContainer),
	isSfbMinBtnVisible: isVisible(sfbMinBtn),
	isSfbCloseBtnVisible: isVisible(sfbCloseBtn),
	isSkypeModalVisible: isVisible(skypeModal),
	isDetailsVisible: isVisible(requesterDetails),
	isRecentModalVisible: isVisible(recentTicketsModal),
	isRecentTicketsVisible: isVisible(recentTickets),
	isRecentTicketsHidden: isHidden(recentTickets),
	isRecentTicketItemVisible: isVisible(recentTicketItem),


	//text 
	dateFieldValue: value(scheduledDateFieldValue),
	startTimeValue: text(startTimeFieldValue),
	endTimeValue: text(endTimeFieldValue),
	meetingScheduledDateValue: text(meetingScheduledDate),
	meetingScheduledTimeValue: text(meetingScheduledTime),
	chatReqNameValue: text(chatReqName),

	salesforceInfo: text('.ember-alert-info'),
	salesforceError: text('.ember-alert-error'),

	salesforceSectionCount: count('[data-test-id="salesforce-title"]'),
	salesforceFields: count('[data-test-id="salesforce-row-content-0"]'),
	// clickable
	clickChevron: clickable(chevron),
	clickRecentTickets: clickable(recentTickets),
	clickRecentItemsLink: clickable(recentTicketItemLink),
	office365MeetingFormBtnClick: clickable(office365MeetingFormBtn),

	//count
	countRecentTickets: count('.recent-ticket-container'),

	//hasClass
	hasRecentTicketItem: hasClass('.subject-text', 'a', { multiple: true }),
	clickSkypeBtn: clickable(skypeBtn),
	clickViewMoreBtn: clickable(viewMore),
	clickCrmSwitchDropdown: clickable(crmSwitchDropdown),
	clickCrmSalesforceItem: clickable('[data-test-id="crm-app-switch-dropdown-list"] > [role="menuitem"]:nth-child(2)'),
	salesforceViewMore: clickable('.salesforce-view-more-0 button'),
	clickScheduleMeetingLink :clickable(scheduleMeetingLink),
	clickMeetingSlot: clickable(meetingSlot),
	clickScheduleBtn: clickable(scheduleBtn),
	clickSfbBtn: clickable(sfbBtn),
	clickSfbMinBtn: clickable(sfbMinBtn),
	clickSfbCloseBtn: clickable(sfbCloseBtn),

	salesforceFieldsContent: collection('[data-test-id="salesforce-row-content-0"]', {
		key: text('.salesforce-requester-details__row-key'),
		value: text('.salesforce-requester-details__row-value')
	})
});
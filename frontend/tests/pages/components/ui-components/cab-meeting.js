import {  isVisible, create, clickable, fillable } from 'ember-cli-page-object';

export default create({
	cabMeetingVisible: isVisible('.cab-meeting-wrapper'),
	entitiesNavigationVisible: isVisible('.entities-navigation'),
	goToPrevEntityVisible: isVisible('#go-to-prev-entity'),
	goToNextEntityVisible: isVisible('#go-to-next-entity'),
	goToCalendarVisible: isVisible('#go-to-calendar'),
	addCommentVisible: isVisible('#add-comment'),
	exitMeetingVisible: isVisible('#exit-meeting'),
	endMeetingVisible: isVisible('#end-meeting'),

	commentModalVisible: isVisible('.comment-modal'),
	fillComment: fillable('.comment-modal textarea'),
	saveComment: clickable('.comment-modal .btn-primary'),

	openDropdown: clickable('.entities-navigation'),
	tooltipExists: isVisible('.tippy-content'),

	goToPrevEntity: clickable('#go-to-prev-entity'),
	goToNextEntity: clickable('#go-to-next-entity'),
	goToCalendar: clickable('#go-to-calendar'),
	addComment: clickable('#add-comment'),
	exitMeeting: clickable('#exit-meeting'),
	cancelComment: clickable('.comment-modal [data-test-id="modal-cancel"]'),

	endMeeting: clickable('#end-meeting'),
	endMeetingModalVisible: isVisible('.end-meeting-confirm-modal'),
	endMeetingSendSummary: clickable('.end-meeting-confirm-modal [data-test-id="modal-submit"]'),
	skipSummary: clickable('.end-meeting-confirm-modal [data-test-id="modal-cancel"]'),

	summaryModalVisible: isVisible('.meeting-summary-form-modal'),
	sendSummary: clickable('.meeting-summary-form-modal .btn-primary'),
	cancelSummary: clickable('.meeting-summary-form-modal [data-test-id="modal-cancel"]'),
	cancelEndMeeting: clickable('.end-meeting-confirm-modal .btn'),
});
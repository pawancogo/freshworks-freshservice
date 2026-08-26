import {
	create,
	clickable,
	hasClass,
	count,
	isPresent
} from 'ember-cli-page-object';

export default create({
	statusDropdownClick: clickable('[data-test-field-name="status"] .ember-power-select-trigger'),
	statusChoiceClick: clickable('[data-option-index="0"]'),
	resetTrigger: clickable('#view-query-form-reset'),
	applyFilterBtnState: hasClass('disabled', '[data-test-id="view-query-form-submit"]'),
	optionChoices: count('.ember-power-select-multiple-option'),

	// Work calendar → Change schedule dropdown (FS-301773 / TC-61827605–61827606)
	changeScheduleDropdownTrigger: clickable('[data-test-id="calendar-type-change-schedule-trigger"] button'),
	cabMeetingScheduleLinkIsPresent: isPresent('[data-test-id="go-to-cab_meeting-calendar"]'),
	maintenanceWindowScheduleLinkIsPresent: isPresent('[data-test-id="go-to-maintenance_window-calendar"]'),

	// Change calendar export modal (FS-301773 / TC-61827607)
	exportToolbarButton: clickable('.fc-export-button'),
	exportCalendarFormIsPresent: isPresent('[data-test-id="export-calendar-form"]'),
	exportFilterCheckboxCount: count('.export-calendar-filters input[type="checkbox"]'),
	exportCabMeetingCheckboxIsPresent: isPresent('.export-calendar-filters [data-test-field-name="cab_meeting"]'),

	// cab meeting filter checkbox
	cabMeetingFilterCheckboxIsPresent: isPresent('#work-calendar-entity-checkboxes [data-test-field-name="cab_meeting"]')
});

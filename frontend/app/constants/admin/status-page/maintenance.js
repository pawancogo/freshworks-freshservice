const SCHEDULE_MAINTENANCE_FORM_ERRORS = {
	MAINTENANCE_ALREADY_PUBLISHED: "maintenance_already_published",
	CAN_NOT_BE_EARLIER_THAN_START: "ended_at_gt_started_at",
	IS_NOT_VALID_ISO: "invalid_iso8601_date",
	INVALID_START_DATE: "started_at_lt_current_time",
	PAST_DATE_NOT_ALLOWED: "past_date_not_allowed"
}

const STATUS_MAINTENANCE_STATUS = {
	UPCOMING: 0,
	ONGOING:1,
	COMPLETED: 2
}

const MAINTENANCE_REMINDERS_DURATION_MAP = {
	ONE_DAY: 60*24,
	ONE_HOUR: 60
}

const MAINTENANCE_REMINDERS_ENUMS = {
	ON_START: 1,
	BEFORE: 2,
	BEFORE_START: 2,
	ON_COMPLETE: 3
}

const MAINTENANCE_REMINDERS = {
	BEFORE_ONE_DAY: 'before_one_day',
	BEFORE_ONE_HOUR: 'before_one_hour',
	ON_START: 'on_start',
	ON_COMPLETE: 'on_complete'
}

const CHANNEL_TYPES = {
	SCHEDULE_MAINTENANCE_CREATE: 'SCHEDULE_MAINTENANCE_CREATE',
	SCHEDULE_MAINTENANCE_DETAILS: 'SCHEDULE_MAINTENANCE_DETAILS',
	SCHEDULE_MAINTENANCE_DELETE: 'SCHEDULE_MAINTENANCE_DELETE',
	SCHEDULE_MAINTENANCE_POST_UPDATES: 'SCHEDULE_MAINTENANCE_POST_UPDATES',
	ASSOCIATE_MAINTENANCE_WINDOW: 'ASSOCIATE_MAINTENANCE_WINDOW',
	SCHEDULE_MAINTENANCE_LIST: 'SCHEDULE_MAINTENANCE_LIST',
	STATUS_PAGES_LIST: 'STATUS_PAGES_LIST',
}

const STATUS_MAINTENANCE_STATUS_MAP = {
	0: 'fs.status_page.schedule_maintenance.status.upcoming',
	1: 'fs.status_page.schedule_maintenance.status.ongoing',
	2: 'fs.status_page.schedule_maintenance.status.completed'
}

const STATUS_MAINTENANCE_STATUS_CLASS_MAP = {
	0: 'upcoming',
	1: 'ongoing',
	2: 'completed'
}

const SCHEDULE_MAINTENANCE_IMPACTED_SERVICES_MESSAGES_MAP = {
	'NO_IMPACTED_SERVICES': 'fs.status_page.schedule_maintenance.form.impacted_services_info.no_impacted_services',
	'IMPACTED_SERVICES_NOT_CONFIGURED_WITH_SP_WITH_PERM': 'fs.status_page.schedule_maintenance.form.impacted_services_info.not_configured_with_status_page.with_permission',
	'IMPACTED_SERVICES_NOT_CONFIGURED_WITH_SP_WITHOUT_PERM': 'fs.status_page.schedule_maintenance.form.impacted_services_info.not_configured_with_status_page.without_permission',
	'IMPACTED_SERVICES_SOME_CONFIGURED_WITH_SP_WITH_PERM': 'fs.status_page.schedule_maintenance.form.impacted_services_info.impacted_services_with_display_name.with_permission',
	'IMPACTED_SERVICES_SOME_CONFIGURED_WITH_SP_WITHOUT_PERM': 'fs.status_page.schedule_maintenance.form.impacted_services_info.impacted_services_with_display_name.without_permission',
}

const SCHEDULE_MAINTENANCE_FORM_REMINDERS_MAP = {
	[MAINTENANCE_REMINDERS.BEFORE_ONE_DAY]: { trigger: MAINTENANCE_REMINDERS_ENUMS.BEFORE, options: { value: MAINTENANCE_REMINDERS_DURATION_MAP.ONE_DAY } },
	[MAINTENANCE_REMINDERS.BEFORE_ONE_HOUR]: { trigger: MAINTENANCE_REMINDERS_ENUMS.BEFORE, options: { value:  MAINTENANCE_REMINDERS_DURATION_MAP.ONE_HOUR } },
	[MAINTENANCE_REMINDERS.ON_START]: { trigger: MAINTENANCE_REMINDERS_ENUMS.ON_START },
	[MAINTENANCE_REMINDERS.ON_COMPLETE]: { trigger: MAINTENANCE_REMINDERS_ENUMS.ON_COMPLETE },
}

const SCHEDULE_MAINTENANCE_FORM_SCHEMA = (moment) => {
	let minDate = moment.moment().add(-1, 'days');
	let maxDate = moment.moment().add(180, 'days');
	return {
		name: 'status-maintenance-form',
		formOptions: { class: 'ember-form' },
		fields: [
			{
				inputType: 'text-field',
				name: 'title',
				label: 'fs.status_page.schedule_maintenance.form.maintenance_title_label',
				placeholder:
					'fs.status_page.schedule_maintenance.form.maintenance_title_placeholder',
				autocomplete: 'off',
				editable: true,
				maxlength: 255,
				required: true,
				renderInPlace: true
			},
			{
				inputType: 'textarea-field',
				name: 'description',
				label:
					'fs.status_page.schedule_maintenance.form.maintenance_description_label',
				placeholder:
					'fs.status_page.schedule_maintenance.form.maintenance_description_placeholder',
				autocomplete: 'off',
				editable: true,
				maxlength: 1024,
				required: true,
				renderInPlace: true,
				fieldClasses: 'form-textarea-lg',
				fieldOptions: {
					freddyCopilotOptions: ['writing-assistant']
				}
			},
			{
				name: 'changePeriod',
				inputType: 'render-component',
				fieldOptions: {
					componentPath: 'components/app-components/status-page/maintenance/form/form-section',
					id: 'changePeriod'
				},
				fields: [
					{
						inputType: 'date-time-split-field',
						name: 'startedAt',
						editable: true,
						label: 'fs.status_page.schedule_maintenance.form.start_date',
						required: true,
						fieldOptions: {
							dateFormat: 'YYYY, MMM DD',
							required: true,
							maxDate,
							triggerUpdate: true,
							firstOption: '00:00',
							lastOption: '00:00',
							step: '00:15',
							allowCreateOnBlur: true,
							renderInPlace: true
						}
					},
					{
						inputType: 'date-time-split-field',
						name: 'endedAt',
						editable: true,
						label: 'fs.status_page.schedule_maintenance.form.estimated_end_date',
						required: true,
						fieldOptions: {
							dateFormat: 'YYYY, MMM DD',
							required: true,
							minDate,
							maxDate,
							triggerUpdate: true,
							firstOption: '00:00',
							lastOption: '00:00',
							step: '00:15',
							allowCreateOnBlur: true,
							renderInPlace: true
						}
					},
				]
			},
			{
				name: 'autoCloseOnEndDateSettings',
				inputType: 'render-component',
				fieldOptions: {
					componentPath: 'components/app-components/status-page/maintenance/form/form-section',
					id: 'autoCloseOnEndDateSettings',
				},
				fields: [
					{
						name: 'auto_close_on_end_date_toggle',
						inputType: 'render-component',
						editable: true,
						fieldOptions: {
							componentPath:
								'components/app-components/status-page/maintenance/form/auto-close-on-end-date-toggle',
						},
						fields: [],
					},
				],
			},
			{
				name: 'impactedServices',
				inputType: 'render-component',
				fieldOptions: {
					componentPath: 'components/app-components/status-page/maintenance/form/form-section',
					id: 'impactedServices'
				}
			},
			{
				name: 'sendRemainders',
				inputType: 'render-component',
				fieldOptions: {
					componentPath: 'components/app-components/status-page/maintenance/form/form-section',
					id: 'sendRemainders'
				},
				fields: [
					{
						inputType: 'checkbox-group',
						name: 'notifyOptionsList',
						label: 'fs.status_page.schedule_maintenance.form.send_reminders_hint',
						hintClasses: 'remainders-hint',
						indeterminate: true,
						optionValuePath: 'id',
						optionLabelPath: 'value',
						editable: true,
						disableCamelize: true,
						required: false,
						renderInPlace: true,
						fieldClasses: 'reminders-checkbox-field',
						getChoices: [
							{
								id: MAINTENANCE_REMINDERS.BEFORE_ONE_DAY,
								value: 'fs.status_page.schedule_maintenance.form.one_day'
							},
							{
								id: MAINTENANCE_REMINDERS.BEFORE_ONE_HOUR,
								value: 'fs.status_page.schedule_maintenance.form.one_hour'
							},
							{
								id: MAINTENANCE_REMINDERS.ON_START,
								value: 'fs.status_page.schedule_maintenance.form.at_start'
							},
							{
								id: MAINTENANCE_REMINDERS.ON_COMPLETE,
								value: 'fs.status_page.schedule_maintenance.form.on_completion'
							}
						]
					}
				]
			}
		]
	};
};

export {
	SCHEDULE_MAINTENANCE_FORM_SCHEMA,
	SCHEDULE_MAINTENANCE_FORM_REMINDERS_MAP,
	SCHEDULE_MAINTENANCE_IMPACTED_SERVICES_MESSAGES_MAP,
	SCHEDULE_MAINTENANCE_FORM_ERRORS,
	MAINTENANCE_REMINDERS,
	MAINTENANCE_REMINDERS_ENUMS,
	MAINTENANCE_REMINDERS_DURATION_MAP,
	CHANNEL_TYPES,
	STATUS_MAINTENANCE_STATUS_MAP,
	STATUS_MAINTENANCE_STATUS_CLASS_MAP,
	STATUS_MAINTENANCE_STATUS
}
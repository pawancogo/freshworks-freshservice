const EP_FORM = (intl) => {
	return {
		name: 'oncall-ep-create-form',
		formOptions: { reApplyValidations: true },
		showErrorMessage: true,
		fields: [
			{
				name: 'name',
				label: intl.t('fs.oncall_schedule.ep.show.name'),
				placeholder: intl.t('fs.oncall_schedule.ep.show.name'),
				fieldClasses: 'field-name',
				inputType: 'text-field',
				editable: true,
				required: true,
				autocomplete: 'off',
				autofocus: true,
			},
			{
				name: 'shiftIds',
				label: intl.t('fs.oncall_schedule.ep.show.choose_shift'),
				placeholder: intl.t('fs.oncall_schedule.ep.show.choose_shift'),
				required: true,
				fieldClasses: 'field-shifts',
				inputType: 'multi-select-dropdown-field',
				renderInPlace: true,
				editable: true,
				optionLabelPath: 'name',
				optionValuePath: 'id',
				getChoices: [],
			},
			{
				name: 'conditions',
				inputType: 'render-component',
				fieldOptions: {
					componentPath:
						'admin/itom/oncall-schedules/escalation-policies/show/form/conditions',
				},
				fields: [],
			},
			{
				name: 'escalation_policy_path',
				inputType: 'render-component',
				fieldOptions: {
					componentPath:
						'admin/itom/oncall-schedules/escalation-policies/show/form/escalation-paths',
				},
				fields: [],
			},
			{
				name: 'stakeholders',
				inputType: 'render-component',
				fieldOptions: {
					componentPath:
						'admin/itom/oncall-schedules/escalation-policies/show/form/stakeholder',
				},
				fields: [],
			},
		],
	};
};

const NOTIFY_TIME_UNITS_OPTIONS = (intl) => {
	return [
		{ id: 'mins', value: intl.t('fs.oncall_schedule.notify_time_format.mins') },
		{ id: 'hours', value: intl.t('fs.oncall_schedule.notify_time_format.hours') },
	];
};

const NOTIFIER_COUNT = {
	ESCALATION_PATH: { min: 1, max: 15 },
	STAKEHOLDERS: { min: 1, max: 10 },
};

const STAKEHOLDER_NOTIFY_IN_MINS = {
	MIN: 0,
	DEFAULT: 2,
	MAX: 30,
};

const NOTIFICATION_CHANNELS = {
	fieldChoices: [
		{ value: 0, text: 'Call' },
		{ value: 1, text: 'SMS' },
		{ value: 2, text: 'Email' },
		{ value: 3, text: 'Slack' },
		{ value: 5, text: 'Push notification' },
		{ value: 6, text: 'MS Teams' },
		{ value: 7, text: 'WhatsApp' },
	],
};

const NOTIFY_INTERVAL_IN_MINS = {
	HOUR: 60,
	MIN: 1,
	ONE_DAY: 1440,
};

const NOTIFY_TOTAL_INTERVAL_HOURS = 24;
const MAX_EP_LEVEL = 5;
const MAX_PATH_IN_EP_LEVEL = 3;
const EP_ALL_SHIFTS_ID = '-1';

const EP_NOTIFIER_TYPES = {
	SHIFT_ROSTER: 0,
	AGENT: 1,
};

const NOTIFIERS_AGENT_ATTRS = {
	id: 'product_user_id',
	email: 'email',
	groupIds: 'groups_payload',
	mobile: 'mobile',
	name: 'name',
	phone: 'phone',
	secondEmail: 'second_email',
};
const NOTIFIERS_REQUESTERS_ATTRS = {
	id: 'product_user_id',
	primaryEmail: 'email',
	groupIds: 'groups_payload',
	mobilePhoneNumber: 'mobile',
	name: 'name',
	workPhoneNumber: 'phone',
	secondaryEmails: 'second_email',
};

const ON_CALL_MEMBERS_GROUPS = (intl) => ({
	fieldChoices: [
		{
			id: 'r0',
			label: intl.t('fs.oncall_schedule.ep.member_group.primary'),
			notifier_type: EP_NOTIFIER_TYPES.SHIFT_ROSTER,
			roster_type: 0,
		},
		{
			id: 'r1',
			label: intl.t('fs.oncall_schedule.ep.member_group.secondary'),
			notifier_type: EP_NOTIFIER_TYPES.SHIFT_ROSTER,
			roster_type: 1,
		},
		{
			id: 'r2',
			label: intl.t('fs.oncall_schedule.ep.member_group.tertiary'),
			notifier_type: EP_NOTIFIER_TYPES.SHIFT_ROSTER,
			roster_type: 2,
		},
	],
});

const EP_REPEAT_COUNT = {
	MIN: 0,
	DEFAULT: 2,
	MAX: 5,
};

export {
	EP_FORM,
	NOTIFY_TIME_UNITS_OPTIONS,
	STAKEHOLDER_NOTIFY_IN_MINS,
	NOTIFIER_COUNT,
	NOTIFICATION_CHANNELS,
	NOTIFY_INTERVAL_IN_MINS,
	ON_CALL_MEMBERS_GROUPS,
	EP_NOTIFIER_TYPES,
	NOTIFIERS_AGENT_ATTRS,
	NOTIFIERS_REQUESTERS_ATTRS,
	NOTIFY_TOTAL_INTERVAL_HOURS,
	EP_REPEAT_COUNT,
	MAX_PATH_IN_EP_LEVEL,
	MAX_EP_LEVEL,
	EP_ALL_SHIFTS_ID,
};

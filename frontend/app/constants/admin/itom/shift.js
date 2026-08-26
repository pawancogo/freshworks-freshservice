const REQUESTER_SEARCH_LIST = 'requesters';
const REQUESTER_SEARCH_QUERY = `search/autocomplete/requesters?q=%@&helpdesk_agent=false`;

const EP_NOTIFIER_TYPES = {
	SHIFT_ROSTER: 0,
	AGENT: 1
}

const ON_CALL_MEMBERS_GROUPS = {
	fieldChoices: [{
			text: 'fs.oncall_schedule.ep.member_group.primary',
			notifier_type: EP_NOTIFIER_TYPES.SHIFT_ROSTER,
			roster_type: 0
		},
		{
			text: 'fs.oncall_schedule.ep.member_group.secondary',
			notifier_type: EP_NOTIFIER_TYPES.SHIFT_ROSTER,
			roster_type: 1
		},
		{
			text: 'fs.oncall_schedule.ep.member_group.tertiary',
			notifier_type: EP_NOTIFIER_TYPES.SHIFT_ROSTER,
			roster_type: 2
		}
	]
}

const ESCALATION_LEVELS_DEFAULT_VALUES = [{
		level: 1,
		escalation_level_notifiers: [{
			roster_type: 0,
			notifier_type: EP_NOTIFIER_TYPES.SHIFT_ROSTER
		}]
	}
]

const NOTIFICATION_CHANNELS = {
	fieldChoices: [ { value: 0, text: 'Call' },
									{ value: 1, text: 'SMS' },
									{ value: 2, text: 'Email' },
									{ value: 3, text: 'Slack' },
									{ value: 5, text: 'Push notification' },
									{ value: 6, text: 'MS Teams' },
									{ value: 7, text: 'WhatsApp' }
								]
}

const MAX_EP_LEVELS = 5;

const EP_REPEAT_COUNT = {
	MIN: 0,
	DEFAULT: 2,
	MAX: 5
};

const MAX_NOTIFIER_COUNT = 10

const STAKEHOLDER_NOTIFY_IN_MINS = {
	MIN: 0,
	DEFAULT: 2,
	MAX: 30
};

const SHIFT_ROSTER_RESTRICTION_TYPE = [
	{
		'id':	'TWENTY4X7',
		'value': 'fs.oncall_schedule.shift.roster.shift_restriction_type.24_7_label'
	},
	{
		'id': 'DAY',
		'value': 'fs.oncall_schedule.shift.roster.shift_restriction_type.day_label'
	},
	{
		'id': 'WEEK',
		'value': 'fs.oncall_schedule.shift.roster.shift_restriction_type.week_label'
	},
	{
		'id': 'BUSINESS_HOUR',
		'value': 'fs.oncall_schedule.shift.roster.shift_restriction_type.business_label'
	},
	{
		'id': 'NON_BUSINESS_HOUR',
		'value': 'fs.oncall_schedule.shift.roster.shift_restriction_type.non_business_label'
	}
]

const ROSTER_TYPE_MAP = {
	0: 'PRIMARY',
	1: 'SECONDARY',
	2: 'TERTIARY'
};

const CUSTOM_ROTATION_MAX_LIMIT = {
	HOURS: 48,
	DAYS: 30,
	WEEKS: 52,
	MONTHS: 12,
}

const SHIFT_REMINDER_INTERVAL_IN_MINS = 30;
const MAX_SHIFT_REMINDER_IN_HOURS = 72;
const MIN_SHIFT_REMINDER_IN_MINS = 30;

const CHANNEL_ID_MAP = {
	CALL: 0,
	SMS: 1,
	EMAIL: 2,
	SLACK: 3,
	PUSH_NOTIFICATION: 5,
	MS_TEAMS: 6,
	WHATSAPP: 7
};

export {
	ON_CALL_MEMBERS_GROUPS,
	EP_REPEAT_COUNT,
	EP_NOTIFIER_TYPES,
	MAX_EP_LEVELS,
	STAKEHOLDER_NOTIFY_IN_MINS,
	NOTIFICATION_CHANNELS,
	ESCALATION_LEVELS_DEFAULT_VALUES,
	REQUESTER_SEARCH_LIST,
	REQUESTER_SEARCH_QUERY,
	MAX_NOTIFIER_COUNT,
	ROSTER_TYPE_MAP,
	SHIFT_ROSTER_RESTRICTION_TYPE,
	CUSTOM_ROTATION_MAX_LIMIT,
	SHIFT_REMINDER_INTERVAL_IN_MINS,
	MAX_SHIFT_REMINDER_IN_HOURS,
	MIN_SHIFT_REMINDER_IN_MINS,
	CHANNEL_ID_MAP
}

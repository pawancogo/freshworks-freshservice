const SUPPORT_ARTICLE_LINKS = {
		"SETUP_EP": "https://support.freshservice.com/en/support/solutions/articles/50000009368-designing-an-escalation-policy",
    "VIRTUAL_AGENT_SLACK": "https://support.freshservice.com/en/support/solutions/articles/50000003324-virtual-agent-for-slack",
    "VIRTUAL_AGENT_MSTEAMS": "https://support.freshservice.com/en/support/solutions/articles/50000003080-virtual-agent-for-microsoft-teams",
    "LEARN_MORE": "https://support.freshservice.com/en/support/solutions/articles/50000003776-how-to-use-freshservice-on-call-management",
    "LEARN_MORE_SMS_SUPPORT": "https://support.freshservice.com/en/support/solutions/articles/50000004285-regions-where-sms-support-for-on-call-management-is-available",
    "LEARN_MORE_WHATSAPP_SUPPORT": "https://support.freshservice.com/en/support/solutions/articles/50000004872-notify-on-call-agents-using-whatsapp",
		"SETUP_ONCALL": "https://support.freshservice.com/en/support/solutions/articles/50000003776-how-to-use-freshservice-on-call-management#Create-an-On-Call-Schedule"
}
const SCHEDULE = {
    api: {
        allGroup: '/api/_/groups/all_groups',
        previewUrl: 'schedules/{schedule_id}/shifts/{shift_id}/preview'
    }
};

const FORM_FIELD_API = '/{workspacePath}admin/templates/form_fields';
const ONCALL_PATH = 'oncall/{workspacePath}';
const ONCALL_ACCOUNT_META_API = 'oncall/accounts/meta';

const SHIFT = {
    api: {
        schedule: 'shift-events/current?schedule_id=%@'
    }
};

const NOTIFY_IN_MINS = {
	MIN: 0,
    DEFAULT: 5,
	MAX: 30
};

const TIME_OF_THE_DAY = [
    { time: "0000", label12format: "12:00 AM", label24format : "00:00" },
    { time: "0400", label12format: "4:00 AM", label24format : "04:00" },
    { time: "0800", label12format: "8:00 AM", label24format : "08:00" },
    { time: "1200", label12format: "12:00 PM", label24format : "12:00" },
    { time: "1600", label12format: "4:00 PM", label24format : "16:00" },
    { time: "2000", label12format: "8:00 PM", label24format : "20:00" }
];

const getMonthOfYear = (intl, i) => {
    const months = [
        { name: "jan", label: intl.t("fs.common.short_months.jan"), days: 31 },
        { name: "feb", label: intl.t("fs.common.short_months.feb"), days: 28 },
        { name: "mar", label: intl.t("fs.common.short_months.mar"), days: 31 },
        { name: "apr", label: intl.t("fs.common.short_months.apr"), days: 30 },
        { name: "may", label: intl.t("fs.common.short_months.may"), days: 31 },
        { name: "jun", label: intl.t("fs.common.short_months.jun"), days: 30 },
        { name: "jul", label: intl.t("fs.common.short_months.jul"), days: 31 },
        { name: "aug", label: intl.t("fs.common.short_months.aug"), days: 31 },
        { name: "sep", label: intl.t("fs.common.short_months.sep"), days: 30 },
        { name: "oct", label: intl.t("fs.common.short_months.oct"), days: 31 },
        { name: "nov", label: intl.t("fs.common.short_months.nov"), days: 30 },
        { name: "dec", label: intl.t("fs.common.short_months.dec"), days: 31 }
    ];
    return months[i];
}

const views = [
    { name: "day", label: "fs.common.date.day"},
    { name: "week", label: "fs.common.date.week"}
];

const ROSTERS = [
    "PRIMARY", "SECONDARY", "TERTIARY"
];

const DAYS_OF_THE_WEEK = [
		"SUN",
		"MON",
    "TUE",
    "WED",
    "THU",
    "FRI",
    "SAT"
];

const ROTATION_TYPE = [
	"DAILY",
	"WEEKLY",
	"CUSTOM",
	"MONTHLY"
]

const CUSTOM_ROTATION = [
    "HOURS",
    "DAYS",
    "WEEKS",
		"MONTHS"
]

const CUSTOM_ROTATION_MAX_DURATION = {
	'DAYS': 365,
	'WEEKS': 52,
	'HOURS': 8760,
	'MONTHS': 12
}

const RTL_LANGUAGES = ['ar','he'];

const AGENT_AVATAR_BG_COLORS_COUNT = 25;

const URLS = {
	"UPDATE_AGENT_CONTACT": "ocs/users/bulk-update",
	"DOWNLOAD_REQUESTER_CSV": "ocs/users/export-requesters?ids=",
	"DOWNLOAD_AGENT_CSV": "ocs/users/export-agents?ids=",
	"VCF": "downloads/vcf"
}

const NOTIFY_INTERVAL_IN_MINS = {
	'hour': 60,
	'min': 1,
	'ONE_DAY': 1440
}

const NOTIFY_TIME_UNITS_OPTIONS = (intl) => {
	return [
		{
			'id': 'hour',
			'value': intl.t('fs.oncall_schedule.notify_time_format.hours')
		},
		{
			'id': 'min',
			'value': intl.t('fs.oncall_schedule.notify_time_format.mins')
		},
	]
}

const ON_CALL_RESPONDER_STATUS = {
	'PENDING': 1,
	'NOTIFICATION_TRIGGERED': 16,
	'ACKNOWLEDGED': 2,
	'RESOLVED': 4,
	'ESCALATED': 6,
	'UNACKNOWLEDGED': 14,
	'STOPPED': 15,
	'NOTIFICATION_NOT_TRIGGERED': 17,
	'INVALID_DATA': 13,
	'NO_MATCHING_EP_FOUND': 18
}

const ON_CALL_RESPONDER_STATUS_LABEL_MAPPING = (intl) => {
	return {
		'0': { 'status': '0', 'label': 'success', 'icon': 'checkmark-green' },
		'1': { 'status': intl.t('fs.tickets.oncall_details.status.pending'), 'label': 'warning', 'icon': 'pending-orange' },
		'16': { 'status': intl.t('fs.tickets.oncall_details.status.notification_triggered'), 'label': 'info', 'icon': 'checkmark-green' },
		'2': { 'status': intl.t('fs.tickets.oncall_details.status.acknowledged'), 'label': 'success', 'icon': 'checkmark-green' },
		'4': { 'status': intl.t('fs.tickets.oncall_details.status.resolved'), 'label': 'light', 'icon': 'checkmark-green' },
		'6': { 'status': intl.t('fs.tickets.oncall_details.status.escalated'), 'label': 'error', 'icon': 'escalated' },
		'14': { 'status': intl.t('fs.tickets.oncall_details.status.unacknowledged'), 'label': 'error', 'icon': 'cross-red' },
		'15': { 'status': intl.t('fs.tickets.oncall_details.status.stopped'), 'label': 'white', 'icon': 'stop-black' },
		'17': { 'status': intl.t('fs.tickets.oncall_details.status.notification_not_triggered'), 'label': 'grey', 'icon': 'stop-black' },
		'13': { 'status': intl.t('fs.tickets.oncall_details.status.notification_not_triggered'), 'label': 'grey', 'icon': 'stop-black' },
		'18': { 'status': intl.t('fs.tickets.oncall_details.status.notification_not_triggered'), 'label': 'grey', 'icon': 'stop-black' },
	}
}

const CREATE_SCHEDULE_FORM = (intl) => {
    return {
        name: 'schedule-form',
        formOptions: { class: 'ember-form'},
        fields: [
            {
                name: 'name',
                label: intl.t('fs.oncall_schedule.schedule.schedule_name_title'),
                placeholder: intl.t('fs.oncall_schedule.schedule.schedule_name'),
                inputType   : 'text-field',
                editable    : true,
                required    : true,
                autocomplete: "off",
            },
            {
                name: 'agentGroupId',
                label: intl.t('fs.oncall_schedule.schedule.agent_group'),
                choices: [],
                placeholder: intl.t('fs.oncall_schedule.schedule.selected_agent'),
                required    : true,
                inputType   : 'power-select-field',
                getChoices: [],
                fieldOptions: {
                    optionsComponent: 'ui-components/dropdown/options-component/option-with-disabled-info'
                },
                renderInPlace  : true,
                editable: true,
                optionLabelPath: 'value',
                optionValuePath : 'id'
            },
            {
                name: 'description',
                label: intl.t('fs.oncall_schedule.schedule.description_title'),
                placeholder: intl.t('fs.oncall_schedule.schedule.description'),
                inputType: 'textarea-field',
                editable : true
            }
        ]
    }
};

export {
    SCHEDULE,
    ROTATION_TYPE,
    CUSTOM_ROTATION,
    TIME_OF_THE_DAY,
    DAYS_OF_THE_WEEK,
    getMonthOfYear,
    views,
    ROSTERS,
    RTL_LANGUAGES,
    NOTIFY_IN_MINS,
    AGENT_AVATAR_BG_COLORS_COUNT,
    SUPPORT_ARTICLE_LINKS,
    SHIFT,
    URLS,
    NOTIFY_TIME_UNITS_OPTIONS,
    NOTIFY_INTERVAL_IN_MINS,
    ON_CALL_RESPONDER_STATUS_LABEL_MAPPING,
    ON_CALL_RESPONDER_STATUS,
    FORM_FIELD_API,
    ONCALL_PATH,
    CREATE_SCHEDULE_FORM,
    ONCALL_ACCOUNT_META_API,
    CUSTOM_ROTATION_MAX_DURATION
};

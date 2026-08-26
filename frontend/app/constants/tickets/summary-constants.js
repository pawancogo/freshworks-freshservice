import { TICKET_STATUS_KEY_BY_VALUE } from 'freshservice/constants/ticket';

const RESOLVED_STATUSES = [
	TICKET_STATUS_KEY_BY_VALUE["RESOLVED"],
	TICKET_STATUS_KEY_BY_VALUE["CLOSED"]
];
// Items created after this date would be eligible for having resolution hours in SLA Summary
const TICKET_CREATED_DATE_CHECKER = "2015-10-10";
const ONE_DAY_VALUE = 1 * 24 * 60 * 60 * 1000;

const ALERT_CONSTANTS = [
	["0", "snooze-off", "fs.integrations.cloudwatch.aws_resume_notification"],
	["1", "snooze-on", "fs.integrations.cloudwatch.aws_stop_notification"]
];

// { 0: 'snooze-off', ...  }
const ALERT_SVG_BY_ID = ALERT_CONSTANTS.reduce((acc, arr) => {
    acc[arr[0]] = arr[1];
    return acc;
}, {});

// { 0: "fs.integrations.cloudwatch.aws_resume_notification", ...  }
const ALERT_TOOLTIP_BY_ID = ALERT_CONSTANTS.reduce((acc, arr) => {
    acc[arr[0]] = arr[2];
    return acc;
}, {});

const RESUME_STATUS = 0;
const DROP_STATUS = 1;

export {
	RESOLVED_STATUSES,
	TICKET_CREATED_DATE_CHECKER,
	ONE_DAY_VALUE,
	ALERT_SVG_BY_ID,
	ALERT_TOOLTIP_BY_ID,
	RESUME_STATUS,
	DROP_STATUS
};

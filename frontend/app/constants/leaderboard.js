const FIELD_MONTH = [
	{ value: 'current_month',		key: 'fs.common.date.current_month' },
	{ value: 'last_month', 			key: 'fs.common.date.last_month' },
	{ value: '2_months_ago', 		key: 'fs.common.date.two_months_ago' },
	{ value: '3_months_ago', 		key: 'fs.common.date.three_months_ago' }
];

const CATEGORY_KEYS = [ 'mvp', 'love', 'sharpshooter', 'speed' ];

// URL and query values
const AGENTS_URL = 'helpdesk/leaderboard/agents';
const GROUPS_URL = 'helpdesk/leaderboard/groups';
const PER_PAGE = 50;

export {
	FIELD_MONTH,
	CATEGORY_KEYS,
	AGENTS_URL,
	GROUPS_URL,
	PER_PAGE
}

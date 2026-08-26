// Default only. Custom statuses are available via moduleField service.
const CHANGE_STATUSES = {
	1: 'Open',
	2: 'Planning',
	3: 'Awaiting Approval',
	4: 'Pending Release',
	5: 'Pending Review',
	6: 'Closed',
};

// Default statuses only.
const CHANGE_STATUS_KEY_BY_VALUE = Object.keys(CHANGE_STATUSES).reduce(
	(acc, value) => {
		acc[CHANGE_STATUSES[value].toUpperCase()] = +value;
		return acc;
	},
	{}
);

const RESOLVED_STATES = ['Closed'];

const DEFAULT_FILTERS_WITHOUT_ALTERATION = [
	'impact',
	'risk',
	'status',
	'priority',
	'approval_status',
	'change_type'
];

const DEFAULT_FILTERS = {
	createdAt			: 'created_at',
	yesterday			: 'yesterday',
	today				: 'today',
	tomorrow			: 'tomorrow',
	week				: 'week',
	month 				: 'month',
	year				: 'year',
	status				: 'status',
	impact				: 'impact',
	risk				: 'risk',
	priority			: 'priority',
	approval_status		: 'approval_status',
	change_type			: 'change_type',
	requesterId			: 'requester_id',
	responderId			: 'agent_id',
	departmentId		: 'department_id',
	category			: 'category',
	subCategory			: 'sub_category',
	itemCategory		: 'item_category',
	groupId				: 'group_id',
	workspaceId			: 'workspace_id',
};

export {
	CHANGE_STATUSES,
	CHANGE_STATUS_KEY_BY_VALUE,
	RESOLVED_STATES,
	DEFAULT_FILTERS_WITHOUT_ALTERATION,
	DEFAULT_FILTERS
};

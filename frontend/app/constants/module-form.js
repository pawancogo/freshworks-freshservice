// Default status values ::
// ticket  : 2-Open, 3-Pending, 4-Resolved, 5-Closed
// problem : 1-Open, 2-Change Requested, 3-Closed
// change  : 1-Open, 2-Planning, 3-Approval, 4-Pending Release, 5-Pending Review, 6-closed
// release : 1-Open, 2-On hold, 3-In Progress, 4-Incomplete, 5-Completed

const ENTITY_CLOSED_STATUSES = {
	ticket: { resolved: 4, closed: 5 },
	problem: { closed: 3 },
	change: { closed: 6 },
	release: { closed: 5 }
};

const ENTITY_OPEN_STATUSES = {
	ticket: '2',
	problem: '1',
	change: '2',
	release: '1'
};

// Temp Change - This have to replace with API data
const MAX_CC_EMAIL_COUNT = 2;

export {
	ENTITY_CLOSED_STATUSES,
	MAX_CC_EMAIL_COUNT,
	ENTITY_OPEN_STATUSES
};
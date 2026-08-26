const RELEASE_PLANNING_FIELDS = [
	{
		id: 'build_plan',
		title: 'fs.releases.details.planning.build_plan',
		emptyText: 'fs.releases.details.planning.build_plan_empty_text',
		successMsg: 'fs.releases.details.planning.build_plan_save_success',
		deleteSuccessMsg: 'fs.releases.details.planning.build_plan_delete_success',
		editText: 'fs.releases.details.planning.edit_release_build_plan',
		addText: 'fs.releases.details.planning.new_release_build_plan',
		fieldName: 'build_plan'
	},
	{
		id: 'test_plan',
		title: 'fs.releases.details.planning.test_plan',
		emptyText: 'fs.releases.details.planning.test_plan_empty_text',
		successMsg: 'fs.releases.details.planning.test_plan_save_success',
		deleteSuccessMsg: 'fs.releases.details.planning.test_plan_delete_success',
		editText: 'fs.releases.details.planning.edit_release_test_plan',
		addText: 'fs.releases.details.planning.new_release_test_plan',
		fieldName: 'test_plan'
	}
];


const RELEASE_STATUSES = {
	1: 'Open',
	2: 'On Hold',
	3: 'In Progress',
	4: 'Incomplete',
	5: 'Completed',
};

// Default statuses only.
const RELEASE_STATUS_ID_BY_VALUE = Object.keys(RELEASE_STATUSES).reduce(
	(acc, value) => {
		acc[RELEASE_STATUSES[value].toUpperCase()] = +value;
		return acc;
	},
	{}
);

const RELEASE_STATUS_OPEN_OR_RESOLVED = [
	RELEASE_STATUS_ID_BY_VALUE['OPEN'],
	RELEASE_STATUS_ID_BY_VALUE['COMPLETED']
];

export {
	RELEASE_PLANNING_FIELDS,
	RELEASE_STATUS_ID_BY_VALUE,
	RELEASE_STATUSES,
	RELEASE_STATUS_OPEN_OR_RESOLVED
}

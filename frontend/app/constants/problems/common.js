import { ARTICLE_IDS_BY_TYPE } from "../solutions/article";

const PROBLEM_STATUSES = {
	1: 'Open',
	2: 'Requested Changes',
	3: 'Closed',
};

const PROBLEM_STATUS_ID_BY_VALUE = Object.keys(PROBLEM_STATUSES).reduce(
    (acc, id) => {
        acc[PROBLEM_STATUSES[id].toUpperCase()] = +id;
        return acc;
    },
    {}
);

const PROBLEM_PLANNING_FIELDS = [
	{
		id: 'problem_cause',
		title: 'fs.problems.details.analysis.root_cause',
		emptyText: 'fs.problems.details.analysis.root_cause_empty_text',
		successMsg: 'fs.problems.details.analysis.root_cause_save_success',
		deleteSuccessMsg: 'fs.problems.details.analysis.root_cause_delete_success',
		editText: 'fs.problems.edit_problem_cause',
		addText: 'fs.problems.new_problem_cause',
		fieldName: 'problem_cause'
	},
	{
		id: 'problem_impact',
		title: 'fs.problems.details.analysis.impact',
		emptyText: 'fs.problems.details.analysis.impact_empty_text',
		successMsg: 'fs.problems.details.analysis.impact_save_success',
		deleteSuccessMsg: 'fs.problems.details.analysis.impact_delete_success',
		editText: 'fs.problems.edit_problem_impact',
		addText: 'fs.problems.new_problem_impact',
		fieldName: 'problem_impact'
	},
	{
		id: 'problem_symptom',
		title: 'fs.problems.details.analysis.symptoms',
		emptyText: 'fs.problems.details.analysis.symptoms_empty_text',
		successMsg: 'fs.problems.details.analysis.symptoms_save_success',
		deleteSuccessMsg: 'fs.problems.details.analysis.symptoms_delete_success',
		editText: 'fs.problems.edit_problem_symptom',
		addText: 'fs.problems.new_problem_symptom',
		fieldName: 'problem_symptom'
	}
];

const SOLUTIONS_CONFIG = [
	{
		id: 'permanent-solution',
		fieldName: 'permanent-solution',
		addText: 'fs.problems.details.solution.add_permanent_solution',
		addSuccessMsg: 'fs.problems.details.solution.add_success_msg',
		editTooltip: 'fs.common.edit',
		editText: 'fs.problems.details.solution.edit_permanent_solution',
		detachTooltip: 'fs.problems.details.solution.detach',
		detachText: 'fs.problems.details.solution.detach_permanent',
		detachConfirmMsg: 'fs.problems.details.solution.detach_confirm_msg',
		detachSuccessMsg: 'fs.problems.details.solution.detach_success_msg',
		articleTypeId: ARTICLE_IDS_BY_TYPE.PERMANENT,
		labelKey: 'fs.problems.details.solution.permanent',
		title: 'fs.problems.details.solution.permanent'
	},
	{
		id: 'workaround',
		fieldName: 'workaround',
		addText: 'fs.problems.details.solution.add_workaround',
		addSuccessMsg: 'fs.problems.details.solution.add_success_msg',
		editTooltip: 'fs.common.edit',
		editText: 'fs.problems.details.solution.edit_workaround',
		detachTooltip: 'fs.problems.details.solution.detach',
		detachText: 'fs.problems.details.solution.detach_workaround',
		detachConfirmMsg: 'fs.problems.details.solution.detach_confirm_msg',
		detachSuccessMsg: 'fs.problems.details.solution.detach_success_msg',
		articleTypeId: ARTICLE_IDS_BY_TYPE.WORKAROUND,
		labelKey: 'fs.common.workaround',
		title: 'fs.common.workaround'
	}
];

/**
 * Maps solution fields to their business rule field names
 */
const SOLUTION_BR_FIELD_NAMES = {
	'permanent-solution': 'solution',
	'workaround': 'workaround'
};

export {
	PROBLEM_STATUSES,
	PROBLEM_STATUS_ID_BY_VALUE,
	SOLUTIONS_CONFIG,
	PROBLEM_PLANNING_FIELDS,
	SOLUTION_BR_FIELD_NAMES
}

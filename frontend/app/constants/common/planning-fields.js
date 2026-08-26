import { PROBLEM_PLANNING_FIELDS, SOLUTIONS_CONFIG } from '../problems/common';
import { RELEASE_PLANNING_FIELDS } from '../releases/common';

const PLANNING_FIELD_FORM_FIELD  = {
	inputType: 'textarea-field',
	name: 'description',
	editable: true,
	required: true,
	fieldClasses: 'planning-desc-field',
	fieldOptions: {}
}

const MODULE_PLANNING_FIELDS = {
	problem: PROBLEM_PLANNING_FIELDS,
	// change: planning fields will be constructed dynamically and cannot be hardcoded here
	release: RELEASE_PLANNING_FIELDS
}

const MODULE_SOLUTION_FIELDS = {
	problem: SOLUTIONS_CONFIG
}

const MODULE_PLANNING_FIELD_KEY = {
	change: 'change-planning-field',
	problem: 'problem-planning-field'
}

const MODULE_SOLUTION_FIELD_KEY = {
	problem: 'problem-solution-field'
}

export {
	PLANNING_FIELD_FORM_FIELD,
	MODULE_PLANNING_FIELDS,
	MODULE_PLANNING_FIELD_KEY,
	MODULE_SOLUTION_FIELDS,
	MODULE_SOLUTION_FIELD_KEY
}

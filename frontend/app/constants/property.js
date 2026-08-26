const getClosureStatusValuesByModule = (moduleName) => {
	const STATUS_VALUES = {
		'ticket': {
			resolved: 4,
			closed: 5
		},
		'problem': {
			closed: 3
		},
		'release': {
			closed: 5
		},
		'change': {
			closed: 6
		}
	};
	return STATUS_VALUES[moduleName];
}

const getTypesByModule = (moduleName, intl) => {
	const TYPE_VALUES = {
		'ticket': {
			incident: intl.t('fs.modules.Incident'),
			serviceRequest: intl.t('fs.modules.Service_request')
		}
	}

	return TYPE_VALUES[moduleName];
}

const getFieldSuggesterTogglePath = (moduleName) => {
	const TOGGLE_FIELD_SUGGESTER_PATH = {
		'ticket': 'ticket_field_suggester/toggle_for_ticket'
	}

	return TOGGLE_FIELD_SUGGESTER_PATH[moduleName];
}

// When a field value is suggested by freddy, should apply it only if the field has default value set to it
// For most fields default value would be null, but for few non nullable fields, we should define its default value here
// Eg. In ticket, priority is a non nullable field, and its default value is low, i.e '1'
const getNonNullDefaultFieldValuesByModule = (moduleName) => {
	const NON_NULL_DEFAULT_FIELD_NAMES_VALUES = {
		'ticket': {
			"priority": "1",
			"urgency": "1",
			"impact": "1"
		}
	}

	return NON_NULL_DEFAULT_FIELD_NAMES_VALUES[moduleName];
}

// When a field is a suggested by freddy and if it has dependent field, should define it here
// Eg. In ticket if group field is suggested, agent field would have impact due to that
const getDependentFieldForSuggestedFieldByModule = (moduleName) => {
	const DEFAULT_DEPENDENT_FIELDS = {
		'ticket': {
			"groupId": "responderId"
		}
	}

	return DEFAULT_DEPENDENT_FIELDS[moduleName];
}

const TCPR_PRIORITY_MAPPING = {
	1: { name: 'Low', class: 'priority-low'},
	2: { name: 'Medium', class: 'priority-medium'},
	3: { name: 'High', class: 'priority-high'},
	4: { name: 'Urgent', class: 'priority-urgent'}
};

const BADGE_STATE_MAPPINGS = {
	new: 'ember-badge-success',
	customer_responded: 'ember-badge-blue2',
	overdue: 'ember-badge-error',
	elapsed: 'ember-badge-error',
	customer_responded_overdue: 'state-customer_responded_overdue',
	active: 'ember-badge-success',
	deactive:'ember-badge-error',
	inactive: 'ember-badge-grey',
}

export {
	getClosureStatusValuesByModule,
	getFieldSuggesterTogglePath,
	getNonNullDefaultFieldValuesByModule,
	getDependentFieldForSuggestedFieldByModule,
	getTypesByModule,
	TCPR_PRIORITY_MAPPING,
	BADGE_STATE_MAPPINGS
}

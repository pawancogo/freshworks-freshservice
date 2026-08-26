const ENTITY_STATES = {
	ticket: {
		created_at: 'created_at',
		closed_at: 'closed_at',
		resolved_at: 'resolved_at',
		agent_responded_at: 'agent_responded_at',
		requester_responded_at: 'requester_responded_at'
	}
}

const MERGE_SUBJECT_LENGTH = 30;

const MODULE_TAG_NAMESPACE_MAP = {
	ticket: 'Helpdesk::Ticket',
	change: 'Itil::Change',
	solutions: 'Solution::Article'
};

const BUSINESS_AGENT_RESTRICTED_MODULES = ['problem', 'change', 'release'];

const CLOSURE_RULE_SUPPORTED_MODULES = ['ticket', 'problem'];

export {
	ENTITY_STATES,
	MERGE_SUBJECT_LENGTH,
	MODULE_TAG_NAMESPACE_MAP,
	BUSINESS_AGENT_RESTRICTED_MODULES,
	CLOSURE_RULE_SUPPORTED_MODULES
}

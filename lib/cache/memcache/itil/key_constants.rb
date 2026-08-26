module Cache::Memcache::Itil::KeyConstants
	
	MOD_FIELDS = {
		change: :change_fields,
		problem: :problem_fields,
		release: :release_fields
	}

	MOD_DROPDOWN_FIELDS = {
		change: :change_dropdown_fields,
		problem: :problem_dropdown_fields,
		release: :release_dropdown_fields
	}

	MOD_NESTED_FIELDS = {
		change: :change_nested_fields,
		problem: :problem_nested_fields,
		release: :release_nested_fields
	}

	MOD_DATE_FIELDS = {
		change: :change_date_fields,
		problem: :problem_date_fields,
		release: :release_date_fields
	}

	MOD_OBSERVER_RULES = {
		change: :change_observer_rules,
		problem: :problem_observer_rules,
		release: :release_observer_rules
	}

	RULE_TYPE_KEY_MAP = {
		Va::Config::OBSERVER_RULE => :ticket_observer_rules,
		Va::Config::CHANGE_OBSERVER_RULE => :change_observer_rules,
		Va::Config::PROBLEM_OBSERVER_RULE => :problem_observer_rules,
		Va::Config::RELEASE_OBSERVER_RULE => :release_observer_rules
	}

	MOD_MULTI_SELECT_FIELDS = {
		change: :change_multi_select_fields
	}

	ALL_MOD_FIELDS = {
		change: :all_change_fields,
		problem: :all_problem_fields,
		release: :all_release_fields
	}

	TASKABLE_FIELD_MAP = {
		ticket: :ticket_task_fields,
		problem: :problem_task_fields,
		change: :change_task_fields,
		release: :release_task_fields
	}
end

## Saving Closure Rules
status_based_config = Admin::ClosureRulesHelper.status_based_config
ticket_closure_rules_config = {ticket: {
                incident: status_based_config,
                service_request: status_based_config,
                alert: status_based_config
            }.tap { |ticket_hash| ticket_hash[:major_incident] = Admin::ClosureRulesHelper.mi_closure_rule_config if Account.current.features_included?(:major_incident) }
}

Config.closure_rules_ticket = ticket_closure_rules_config.deep_dup

problem_rules_base_config = ["check_incident_closed","check_problem_incompleted_tasks","check_analysis_completed","check_workaround_or_solution_added"]
problem_closure_rules_config = {
    problem: {
        closed: problem_rules_base_config
    }
}

Config.closure_rules_problem = problem_closure_rules_config.deep_dup

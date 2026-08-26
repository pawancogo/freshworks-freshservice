# frozen_string_literal: true

module MajorIncident
  class MiDefaultClosureRuleFixtureService < MajorIncidentFixtureService
    def call
      seed_major_incident_closure_rule
    end

    private

    def seed_major_incident_closure_rule
      it_like_workspaces.each do |workspace|
        workspace.make_current
        existing_closure_rules = ::Config.ws_closure_rules_ticket_config(workspace)
        existing_closure_rules[:ticket][:major_incident] = Admin::ClosureRulesHelper.mi_closure_rule_config
        existing_closure_rules[:workspace] = workspace
        ::Config.ws_closure_rules_ticket = existing_closure_rules
      ensure
        Workspace.reset_current
      end
    end
  end
end

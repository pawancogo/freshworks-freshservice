# frozen_string_literal: true
module ClosureRulesUtil
  include Ticket::ClosureRulesUtil
  include Problem::ClosureRulesUtil

  def closure_rules_validation(model_obj)
    return unless valid_closure_condition?(model_obj)
    # Validate closure rule for major incident only if MI Closure ERM flag is enabled and MI choice enabled for the current workspace
    is_major_incident_ticket = model_obj.is_a?(Helpdesk::Ticket) && model_obj.major_incident?
    return if is_major_incident_ticket && !(model_obj.workspace.major_incident_enabled?)
    config_type = model_obj.is_a?(Helpdesk::Ticket) ? 'ticket' : 'problem'
    closure_rule_type_arr = safe_send("#{config_type}_closure_rules_array", model_obj)
    closure_rules_configs = WorkspaceStrategies::Scoper::ClosureRules.new(mod: :closure_rules, workspace: model_obj.workspace, config_type: config_type).call
    closure_rules = closure_rules_configs.dig(*closure_rule_type_arr) if closure_rules_configs.present?
    ticket_statuses = Helpdesk::TicketStatus.default_statuses_custom_name
    closure_rules.each do |rule|
      if safe_send(rule, model_obj)
        model_obj.errors.add(:closure_rules, {rule.to_s => I18n.t("closure_rules.#{config_type}_errors.#{rule}", Closed: ticket_statuses[:Closed],
          Resolved: ticket_statuses[:Resolved])})
      end
    end
  end

  private

  def valid_closure_condition?(model_obj)
    model_obj.status_changed? && !model_obj.active?
  end
end

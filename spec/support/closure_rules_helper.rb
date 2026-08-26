# frozen_string_literal: true

module ClosureRulesHelper
  def create_closure_rules(type = :ticket)
    config_hash = type.eql?(:ticket) ? (ticket_rules_hash) : (problem_rules_hash)
    @closure_rules = FactoryBot.build(:config, account_id: @account.id, config: config_hash, config_type: ::Config::TYPES[:"closure_rules_#{type}"], created_at: Time.zone.now.to_f, updated_at: Time.zone.now.to_f)
    @closure_rules.save
  end
  def create_ws_closure_rules(workspace_id, type = :ticket)
    config_hash = type.eql?(:ticket) ? (ticket_rules_hash) : (problem_rules_hash)
    @closure_rules = FactoryBot.build(:config, account_id: @account.id, config: config_hash, config_type: ::Config::TYPES[:"closure_rules_#{type}"], created_at: Time.zone.now.to_f, updated_at: Time.zone.now.to_f, workspace_id: workspace_id)
    @closure_rules.save
  end
  def ticket_rules_hash
    { 'ticket' => ({ 'incident' => ({ 'closed' => %w[check_ticket_time_tracker check_ticket_incompleted_tasks check_child_tickets_closed].to_s, 'resolved' => %w[check_ticket_time_tracker check_ticket_incompleted_tasks check_child_tickets_closed_or_resolved].to_s }) }) }
  end
  def problem_rules_hash
    { 'problem' => ({ 'closed' => %w[check_problem_time_tracker check_incident_closed check_problem_incompleted_tasks check_analysis_completed check_workaround_or_solution_added].to_s }) }
  end
end

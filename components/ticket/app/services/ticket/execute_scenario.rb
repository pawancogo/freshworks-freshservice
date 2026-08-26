# frozen_string_literal: true
module Ticket
  class ExecuteScenario < ApplicationService
    include BusinessRules::ExecControllerMethods
    include BusinessRules::Helper::TicketParamsHelper
    attr_reader :tickets, :va_rule

    def initialize(scenario, tickets)
      @va_rule = scenario
      @tickets = tickets
    end

    def call
      if tickets.size.eql?(1)
        single
      else
        multiple
      end
    end

    private

    def single
      @item = tickets.first
      validate_business_rules(:agent, :edit_form, convert_scenario_actions_to_param(@va_rule, @item), nil, @item, false, nil, { render: false, api_layer: Current.private_api? }) if current_account.business_rules_enabled?
      return br_error_scenario_automation if @item.errors[:business_rules].any?

      validate_task_parent_br if validate_task_parent_br?
      return task_parent_br_error_scenario_automation if @item.errors[:business_rules].any?

      @va_rule.trigger_scenario(@item, current_user, :inline)
      @item.skip_closure_rules = true
      if @item.save
        enqueue_asyc_actions
        @item.create_activity(current_user, 'activities.tickets.execute_scenario.long', { scenario_name: @va_rule.name }, 'activities.tickets.execute_scenario.short')
        return
      else
        { item_errors: @item.errors }
      end
    end

    def multiple
      ids = tickets.collect { |ticket| ticket.display_id }
      SidekiqWorker.enqueue(ScenarioBulkExecution, {scenario_id: va_rule.id, ids: ids})
      { ids: ids, status: 202 }
    end

    def enqueue_asyc_actions
      # enqueuing since trigger_actions will be excluding all the async operations like add_task and add_comment
      return if @va_rule.async_actions_set.empty?
      args = {
        account_id: current_account.id,
        ticket_id: @item.id,
        user_id: current_user.id,
        scenario_id: va_rule.id,
        async_actions: @va_rule.async_actions_set.to_a
      }
      SidekiqWorker.enqueue(Admin::ScenarioExecution, args)
    end

    def br_error_scenario_automation
      populate_private_api_br_errors(@item.errors[:business_rules])
    end

    def validate_task_parent_br?
      has_add_task = @va_rule.action_data.any? { |action| action[:name] == VaRule::ADD_TASK }
      has_add_task && current_account.itsm_task_business_rule?
    end

    def task_parent_br_error_scenario_automation
      br_errors = @item.errors[:business_rules].map do |error|
        msg = error.is_a?(Hash) ? error.values.first : error
        msg = I18n.t("js_translations.business_rules.error_messages.#{msg}_disabled") if Current.private_api? && msg.is_a?(String) && BusinessRules::Constants::TASK_BR_ACTIONS.include?(msg)
        { error_type: :validation, field_display_name: msg }
      end
      ItilBusinessRuleCore::ControllerUtil.populate_br_errors(br_errors, Current.private_api?)
    end

    def validate_task_parent_br
      task_action_name = Task::ParentBusinessRules::Constants::ACTION_TO_TASK_ACTION_NAME[:create]
      options = {render: false, br_action_explicit_verify: task_action_name, api_layer: Current.private_api?}
      validate_business_rules(:agent, :edit_form, {}, nil, @item, false, nil, options)
    end
  end
end

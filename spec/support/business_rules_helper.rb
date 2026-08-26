# frozen_string_literal: true

module BusinessRulesHelper
  def business_rule
    BusinessRule.last || create_br
  end

  def create_br(params = {})
    business_rule = Account.current.business_rules.new
    business_rule.name = Faker::Lorem.words(number: 10).join(' ')
    business_rule.description = Faker::Lorem.paragraph
    business_rule.flags = params[:flags] || 1
    business_rule.user_type = BusinessRules::Constants::USER_TYPE[:agent]
    br_module_type(params, business_rule)
    br_rule_data(params, business_rule)
    br_form_type(params, business_rule)
    br_state(params, business_rule)
    br_rule_type(params, business_rule)
    br_position(params, business_rule)
    business_rule.item_id = params[:item_id]
    business_rule.save
    business_rule
  end

  def br_position(params, business_rule)
    business_rule.position = Account.current.business_rules.maximum(:position).to_i + 1
  end

  def br_state(params, business_rule)
    business_rule.state = params[:state] || BusinessRules::Constants::STATE[:draft]
  end

  def br_form_type(params, business_rule)
    business_rule.form_type = params[:new_form] || params[:form_type] || BusinessRules::Constants::FORM_TYPE[:new_form]
  end

  def br_module_type(params, business_rule)
    business_rule.module_type = params[:module_type] || BusinessRules::Constants::MODULE_TYPE[:ticket]
  end

  def br_rule_type(params, business_rule)
    business_rule.rule_type = params[:rule_type] || BusinessRules::Constants::RULE_TYPE[:client_side]
  end

  def br_rule_data(params, business_rule)
    business_rule.rule_data = params[:rule_data] || { condition_data: { any: [{name: 'email', operator: 'is_not', value: 'test@1234.com', evaluate_on: 'current_user'}]}, action_data: {action: nil} }
  end

  def business_rule_params
    { name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph, module_type: 'ticket', user_type: 'agent', form_type: 'new_form', is_reversible: true, is_validation: false, condition_data: { any: nil}, action_data: {action: nil}, state: 'draft', rule_type: 'client_side'}
  end

  def failed_business_rule_params
    { name: Faker::Lorem.words(number: 100).join(' '), description: Faker::Lorem.paragraph, module_type: 0, user_type: 0, form_type: 0, is_reversible: 'true', is_validation: 'false', condition_data: { any: 0}, action_data: {action: 0}, state: 0, rule_type: 0}
  end

  def br_params_with_all_actions
    {
      rule_data: { action_data: { action: [{name: %w(status), property: 'hide'}, {name: %w(priority), property: 'show'}, {name: %w(impact), property: 'mandate'}, {name: %w(group_id), property: 'unmandate'}, {name: %w(department_id), property: 'enable'}, {name: %w(category), property: 'disable'}, {name: %w(group_id), values: [1, 2, 3, 4], property: 'populate'}, {name: %w(responder_id), values: [1], property: 'remove'} ]}, condition_data: { all: nil }},
      new_form: BusinessRules::Constants::FORM_TYPE[:both],
      state: BusinessRules::Constants::STATE[:active],
      rule_type: BusinessRules::Constants::RULE_TYPE[:both]
    }
  end

  def br_with_move_form_actions(params = {})
    if params&.dig(:module_type)&.to_sym == :change
      agent_field =  'owner_id'
    else
      agent_field =  'responder_id'
    end
    {
      rule_data: {
        action_data: { action: [{name: [agent_field], property: 'mandate', execute_on: {agent_field.to_sym => ['move']}},
                                            {name: %w(group), property: 'disable', execute_on: {group_id: ['move']}},
                                            {name: %w(group_id), values: [1, 2, 3, 4], property: 'populate', execute_on:{group_id: ['move']}},
                                            {name: %w(responder_id), values: [1], property: 'remove', execute_on:{group_id: ['move']}}]},
        condition_data: { all: []}
      },
      form_type: BusinessRules::Constants::FORM_TYPE[:edit_form],
      state: BusinessRules::Constants::STATE[:active],
      rule_type: BusinessRules::Constants::RULE_TYPE[:both],
      flags: 8,
      module_type: BusinessRules::Constants::MODULE_TYPE[params&.dig(:module_type)&.to_sym] || BusinessRules::Constants::MODULE_TYPE[:ticket]
    }
  end

  def br_with_ticket_form_actions(params = {})
    {
      rule_data: {
        action_data: { action: [{name: %w(agent), property: 'mandate', execute_on: {}},
                                {name: %w(group), property: 'disable', execute_on: {}}]},
        condition_data: { all: []}
      },
      form_type: BusinessRules::Constants::FORM_TYPE[:edit_form],
      state: BusinessRules::Constants::STATE[:active],
      rule_type: BusinessRules::Constants::RULE_TYPE[:both],
      flags: 4,
      module_type: BusinessRules::Constants::MODULE_TYPE[params&.dig(:module_type)&.to_sym] || BusinessRules::Constants::MODULE_TYPE[:ticket]
    }
  end

  def br_with_validation_actions
    {
      rule_data:{
        action_data: { action: [{name: %w(due_by), property: 'mandate'}, {name: %w(priority), property: 'mandate'}, {name: %w(impact), property: 'mandate'}, {name: %w(group_id), property: 'mandate'}, {name: %w(department_id), property: 'mandate'}, {name: %w(category), property: 'mandate'}, {name: %w(responder_id), property: 'mandate'}]},
        condition_data: { all: []}
      },
      form_type: BusinessRules::Constants::FORM_TYPE[:edit_form],
      state: BusinessRules::Constants::STATE[:active],
      rule_type: BusinessRules::Constants::RULE_TYPE[:both],
      flags: 12,
      module_type: BusinessRules::Constants::MODULE_TYPE[:ticket]
    }
  end
end

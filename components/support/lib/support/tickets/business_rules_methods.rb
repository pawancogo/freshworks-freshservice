# frozen_string_literal: true
module Support::Tickets::BusinessRulesMethods
  include BusinessRules::ModelHelper

  private

  def business_rules_json(module_type, form_type, item_ids = nil, **options)
    rules = BusinessRuleBlueprint.render_as_json(business_rules_scoper(module_type, form_type, item_ids, **options), view: :public_api_show)
    handle_overriding_reversals(rules, :support_v2)
  end

  def business_rules_scoper(module_type, form_type, item_ids = nil, **options)
    filter = {
      module_type: MODULE_TYPE[module_type],
      form_type: [FORM_TYPE[form_type.to_sym], FORM_TYPE[:both]],
      user_type: [USER_TYPE[:requester], USER_TYPE[:both]],
      rule_type: RULE_FILTER[:client_side]
    }

    if module_type == :ticket
      ws_ids = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
      ws_ids.push(options[:workspace_id]) if options[:workspace_id].present?
      filter.merge!(workspace_id: ws_ids)
    end

    filter.merge!(item_id: item_ids) if module_type.eql?(:service_request)

    result = current_account.business_rules.by_status(:active).where(filter)
    Workspace.ws_execution_rules_order(result, workspace_id: :asc, position: :asc)
  end

  def contact_details
    return {} unless current_user
    current_user.as_blueprint(view: :support_business_rules)
  end

  def stringify_values(input_hash)
    input_hash.transform_values do |value|
      next value.map(&:to_s) if value.is_a?(Array)
      next value.to_s if value.is_a?(Numeric)
      value
    end
  end
end

# frozen_string_literal: true

module BusinessRules::Helper::TicketParamsHelper
  # rubocop:disable Metrics/AbcSize
  def convert_scenario_actions_to_param(va_rule, ticket)
    consolidated_br_params = {}
    va_rule.actions.each do |action|
      # pick take only valid attributes into the hash
      action_name = action.act_hash[:name].eql?('set_nested_fields'.freeze) ? action.act_hash[:category_name] : action.act_hash[:name]
      if ticket.respond_to?(action_name)
        if Account.current.ticket_fields_from_cache.detect { |f| f.field_name.eql?(action_name.freeze) }.is_default_field?
          consolidated_br_params[action_name] = action.act_hash[:value]
        else
          consolidated_br_params[:custom_field] = {} unless consolidated_br_params[:custom_field].present?
          consolidated_br_params[:custom_field][action_name] = action.act_hash[:value]
        end
        # Extract nested field values (L2, L3) from nested_rules for set_nested_fields actions (when flag enabled)
        extract_nested_fields_from_action(action, ticket, consolidated_br_params) if Account.current.er_scenario_nested_fields?
      elsif action_name.eql?('add_tag'.freeze)
        consolidated_br_params['helpdesk'] ||= {}
        consolidated_br_params['helpdesk']['tags'] = action.act_hash[:value]
      elsif Account.current.all_ticket_custom_fields.detect { |x| x.name == action_name && !x.default }.present?
        consolidated_br_params[:custom_field] ||= {}
        consolidated_br_params[:custom_field][action_name] = action.act_hash[:value]
      end
    end
    consolidated_br_params
  end

  private

  # Extracts nested field values (L2, L3) from nested_rules for set_nested_fields actions.
  # If user gives L2/L3 we set that value; if not (empty/blank) we set nil so the key is present and BR runs.
  def extract_nested_fields_from_action(action, ticket, consolidated_br_params)
    return unless action.act_hash[:name].eql?('set_nested_fields'.freeze) && action.act_hash[:nested_rules].present?

    nested_rules = action.act_hash[:nested_rules].map(&:symbolize_keys)
    nested_rules.each do |nested_field|
      nested_field_name = nested_field[:name]
      next if nested_field_name.blank?
      next unless ticket.respond_to?(nested_field_name)

      nested_field_value = nested_field[:value]
      value = nested_field_value.presence # blank? -> nil, otherwise the value
      is_default_nested = Helpdesk::NestedTicketField::ITIL_CATEGORY_LEVELS.include?(nested_field_name.to_sym)
      if is_default_nested
        consolidated_br_params[nested_field_name] = value
      else
        consolidated_br_params[:custom_field] ||= {}
        consolidated_br_params[:custom_field][nested_field_name] = value
      end
    end
  end
  # rubocop:enable Metrics/AbcSize
end

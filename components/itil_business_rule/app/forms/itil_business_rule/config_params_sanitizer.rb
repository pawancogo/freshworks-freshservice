# frozen_string_literal: true

module ItilBusinessRule
  class ConfigParamsSanitizer
    include ItilBusinessRule::Utils::FormFlagsHelper
    ENUM_FIELDS = {
      user_type: ItilBusinessRule::Constants::USER_TYPE,
      form_type: ItilBusinessRule::Constants::FORM_TYPE,
      rule_type: ItilBusinessRule::Constants::RULE_TYPE,
      module_type: ItilBusinessRule::Constants::MODULE_TYPE,
      state: ItilBusinessRule::Constants::STATE
    }.freeze

    attr_accessor :params
    def initialize(params:, current_workspace: ::Workspace.current)
      @params = params
      @current_workspace = current_workspace
    end

    def sanitize
      sanitize_enum_fields
      sanitize_text_fields
      set_workspace_context
      sanitize_condition_data
      sanitize_action_data
      set_flags
      restructure_rule_data
      params
    end

    private

    def sanitize_enum_fields
      ENUM_FIELDS.each do |key, enum_map|
        val = params[key]
        params[key] = enum_map[val.to_sym] if val
      end
    end

    def sanitize_text_fields
      params[:description] = sanitize_value(params[:description]) if params[:description]
      params[:name] = sanitize_value(params[:name]) if params[:name]
    end

    def set_workspace_context
      params[:workspace_id] = @current_workspace.display_id
    end

    def sanitize_condition_data
      condition_data = params[:condition_data] || {}

      condition_data.each do |key, conditions|
        if conditions.present?
          sanitize_condition_values(conditions)
        else
          condition_data[key] = nil
        end
      end
    end

    def sanitize_condition_values(conditions)
      conditions.each do |condition|
        next unless condition.dig('value').present? && condition.dig('value').is_a?(String)
        condition['value'] = sanitize_value(condition['value'])
      end
    end

    def sanitize_action_data
      action_data = params[:action_data] || {}
      action_data.each do |_, arr_val|
        arr_val.each do |val|
          next unless val['values'].present? && val['values'].is_a?(Array)

          val['values'].each do |ihash|
            next unless ParamsHelper.hash_like?(ihash)
            sanitize_action_values(ihash)
          end
        end
      end
    end

    def sanitize_action_values(value_hash)
      value_hash.each do |key, value|
        if value.blank?
          value_hash[key] = nil
        elsif value.is_a?(Array)
          value.each do |nested_hash|
            sanitize_action_values(nested_hash) if ParamsHelper.hash_like?(nested_hash)
          end
        end
      end
    end

    def set_flags
      flags = ItilBusinessRule::Constants::NONE
      flags |= ItilBusinessRule::Constants::FLAGS[:is_reversible] if params.delete(:is_reversible)
      if params.delete(:is_validation)
        flags |= ItilBusinessRule::Constants::FLAGS[:is_validation]
        flags |= compute_form_flags_for_validation_rules(params, flags)
      end
      flags |= compute_form_flags(params[:action_data]) if params[:module_type].in?(ItilBusinessRule::Constants::MOVE_FORM_ACTION_SUPPORTED_MODULES)
      params[:flags] = flags
    end

    def restructure_rule_data
      params[:rule_data] = {
        condition_data: params.delete(:condition_data),
        action_data: params.delete(:action_data)
      }
    end

    def sanitize_value(value)
      return value unless value.is_a?(String)

      CGI.unescapeHTML(RailsFullSanitizer.sanitize(Helpdesk::HtmlSanitizer.clean(value)))
    end
  end
end

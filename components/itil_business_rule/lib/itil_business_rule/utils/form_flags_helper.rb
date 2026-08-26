# frozen_string_literal: true

module ItilBusinessRule
  module Utils
    module FormFlagsHelper
      def apply_form_flags(result, filter, module_type)
        return result unless module_type.in?(ItilBusinessRule::Constants::MOVE_FORM_ACTION_SUPPORTED_MODULES)

        flags = ItilBusinessRule::Constants::NONE
        flags |= ItilBusinessRule::Constants::FLAGS[:has_default_form_action] if filter[:filter_by_default_form_action]
        flags |= ItilBusinessRule::Constants::FLAGS[:has_move_form_action] if filter[:filter_by_move_form_action]
        (flags > ItilBusinessRule::Constants::NONE) ? result.with_form_flags(flags) : result
      end

      def compute_form_flags(action_data)
        flags = ItilBusinessRule::Constants::NONE

        action_flag_mapping = {
          ItilBusinessRule::Constants::MOVE_ENTITY_WS_FIELD => [ItilBusinessRule::Constants::FLAGS[:has_move_form_action], ItilBusinessRule::Constants::FLAGS[:has_default_form_action]]
        }

        action_data["action"].each do |action|
          if action["execute_on"].blank?
            flags |= ItilBusinessRule::Constants::BR_ACTION_FLAG_MAPPING["default"]
          else
            action["execute_on"].each do |_, form_types|
              Array(form_types).each do |form_type|
                flags |= ItilBusinessRule::Constants::BR_ACTION_FLAG_MAPPING[form_type]
              end
            end
          end

          mapped_flags = Array(action["name"]).flat_map { |action_name| action_flag_mapping[action_name] || [] }
          mapped_flags.each do |flag|
            flags |= flag
          end
        end
        flags
      end

      def compute_form_flags_for_validation_rules(params, flags)
        return flags unless params[:module_type].in?(ItilBusinessRule::Constants::MOVE_FORM_ACTION_SUPPORTED_MODULES)
        flags |= ItilBusinessRule::Constants::FLAGS[:has_default_form_action]
        flags |= ItilBusinessRule::Constants::FLAGS[:has_move_form_action] if params[:workspace_id] == ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID && params[:form_type] != ItilBusinessRule::Constants::FORM_TYPE[:new_form]
        flags
      end
    end
  end
end

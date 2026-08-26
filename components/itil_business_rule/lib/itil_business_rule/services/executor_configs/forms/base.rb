# frozen_string_literal: true

module ItilBusinessRule
  module Services
    module ExecutorConfigs
      module Forms
        class Base
          include ItilBusinessRule::Constants
          include ItilBusinessRule::Utils::FormFlagsHelper

          def initialize(params:, field_handler_factory: ItilBusinessRule::Services::ExecutorConfigs::CustomFieldHandlerFactory, current_workspace: Workspace.current)
            @params = params
            @module_type = params[:module_type]
            @module_id = params[:module_id]
            @form_type = params[:form_type]
            @user_type = params[:user_type]
            @cf_name_prefix = params[:cf_name_prefix] || ''
            @field_handler_factory = field_handler_factory
            @current_workspace = current_workspace
          end

          def executor_configs_as_json
            raise StandardError, 'Subclasses must implement executor_configs_as_json'
          end

          private

          def load_rules
            rules = ItilBusinessRule::ConfigBlueprint.render_as_json(filter_executor_configs, view: :public_api_show)
            ItilBusinessRule::Services::ExecutorConfigs::RulesProcessor.new(rules_list: rules).process_rules
          end

          def filter_executor_configs
            filter = {
              module_type: ItilBusinessRule::Constants::MODULE_TYPE[@module_type],
              form_type: [ItilBusinessRule::Constants::FORM_TYPE[@form_type], ItilBusinessRule::Constants::FORM_TYPE[:both]],
              user_type: [ItilBusinessRule::Constants::USER_TYPE[@user_type], ItilBusinessRule::Constants::USER_TYPE[:both]],
              rule_type: ItilBusinessRule::Constants::RULE_FILTER[:client_side]
            }
            result = @current_workspace.business_rules.by_status(:active).where(filter)
            result = apply_form_flags(result, @params.slice(:filter_by_default_form_action, :filter_by_move_form_action), filter[:module_type])
            Workspace.ws_execution_rules_order(result, workspace_id: :asc, position: :asc)
          end

          def field_handler
            @field_handler ||= @field_handler_factory.build(params: { module_id: @module_id, module_type: @module_type, cf_name_prefix: @cf_name_prefix })
          end
        end
      end
    end
  end
end

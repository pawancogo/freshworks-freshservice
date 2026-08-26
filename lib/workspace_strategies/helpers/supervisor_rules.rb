# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module SupervisorRules
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private

      def allowed_keys
        @allowed_keys ||= %i[filter_field_groups ignorable_condition_fields department_config_hash
         workspace_condition_field ws_scoper evaluate_ws_conditions? skip_lookup_actions? evaluate_on_type].freeze
      end

      def itsm_filter_field_groups
        @itsm_filter_field_groups ||= [:ticket, :requester_name].freeze
      end

      def msp_filter_field_groups
        ::Workspace.current.global_workspace? ? [:ticket, :contact, :client] : [:ticket, :contact]
      end

      def itsm_ignorable_condition_fields
        @itsm_ignorable_condition_fields ||= [].freeze
      end

      def msp_ignorable_condition_fields
        return [] if Account.current.features_included?(:service_catalog)
        @msp_ignorable_condition_fields ||= ['ticket_type'].freeze
      end

      def itsm_department_config_hash
        @itsm_department_config_hash ||= {}.freeze
      end

      def msp_department_config_hash
        @msp_department_config_hash ||= { name: 'departments', operatortype: 'dropdown', domtype: 'autocompelete_select' }.freeze
      end

      def itsm_workspace_condition_field
        @itsm_workspace_condition_field ||= [].freeze
      end

      def msp_workspace_condition_field
        ::Workspace.current.global_workspace? ? Admin::Constants::SupervisorRuleConstants::WORKSPACE_FIELD : []
      end

      def itsm_ws_scoper(account)
        account.workspaces.visible
      end

      def msp_ws_scoper(account)
        account.workspaces.visible.active_workspaces
      end

      def itsm_evaluate_ws_conditions?(_rule)
        false
      end

      def msp_evaluate_ws_conditions?(rule)
        rule.workspace_id == ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID && rule.filter_data.any? { |cond| cond[:evaluate_on] == 'workspace' }
      end

      def itsm_skip_lookup_actions?
        false
      end

      def msp_skip_lookup_actions?
        ::Workspace.current.global_workspace?
      end

      def itsm_evaluate_on_type(_filter_value, default_evaluate_on)
        default_evaluate_on
      end

      def msp_evaluate_on_type(filter_value, default_evaluate_on)
        filter_value[:evaluate_on]&.to_sym || default_evaluate_on
      end
    end
  end
end

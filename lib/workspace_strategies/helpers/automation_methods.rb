# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module AutomationMethods
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self
      extend LookupDataHelperMethods

      private

      def allowed_keys
        @allowed_keys ||= %i[ticket_type_action task_action_workspace_field resolve_lookup_values show_department_action? agents_data].freeze
      end

      def itsm_ticket_type_action
        { name: 'ticket_type', value: I18n.t('set_type_as'), domtype: 'dropdown',
          choices: ::Workspace.ticket_types(::Workspace.current).collect { |c| [c.value, I18n.t(c.value.tr(' ', '_').downcase)] },
          unique_action: true}
      end

      def msp_ticket_type_action; end

      def itsm_task_action_workspace_field
        choices = ::Account.current.workspaces.visible.collect { |ws| [ws.display_id, ws.name] }
        [{ name: 'workspace_id', label: I18n.t('problem_fields.fields.workspace'), field_type: 'default_workspace', default: true, required: false, choices: choices, date_only: false }]
      end

      def msp_task_action_workspace_field
        @msp_task_action_workspace_field ||= [].freeze
      end

      def itsm_resolve_lookup_values(field, rule_value)
        lookup_values = (::Account.current.ticket_custom_lookup? && field.bo_lookup?) ? LookupFields::ViewHandler.bo_source_values(field.bo_id, rule_value) : LookupFields::ViewHandler.get_datasource_value(field.data_source, rule_value)
        lookup_values.map { |val| { id: val[0].to_i, name: val[1] } } || []
      end

      def msp_resolve_lookup_values(field, rule_value)
        lookup_entity_metadata(field.data_source, rule_value, { include_workspace_data: ::Workspace.current.global_workspace? }).values
      end

      def itsm_show_department_action?
        true
      end

      def msp_show_department_action?
        !(::Workspace.current.global_workspace?)
      end

      def itsm_agents_data
        ::Workspace.bound_identifier.users.technicians
      end

      def msp_agents_data
        ::Account.current.users.technicians
      end
    end
  end
end

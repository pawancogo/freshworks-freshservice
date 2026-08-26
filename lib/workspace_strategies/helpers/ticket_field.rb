# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module TicketField
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      ADDITIONAL_FIELDS = %i(department_id location_id).freeze
      USER_FIELDS = [:requesters, :agents, :all_users].freeze

      private

      def allowed_keys
        @allowed_keys ||= %i[location_field_type ws_level_datasource_ids user_model_datasource_ids dept_loc_datasource_id data_sources data_sources_without_assets static_fields disabled_global_field workspace_for_agent_field ticket_template_field_visibility ticket_template_visibility_text data_source_by_model itam_data_sources].freeze
      end

      def itsm_static_fields
        @itsm_static_fields ||= %w[default_workspace].freeze
      end

      def msp_static_fields
        @msp_static_fields ||= %w[default_workspace default_requester].freeze
      end

      def itsm_location_field_type(_module_name = nil)
        nil
      end

      def msp_location_field_type(_module_name = nil)
        'custom_lookup'
      end

      def itsm_ws_level_datasource_ids(_module_name = nil)
        []
      end

      def msp_ws_level_datasource_ids(module_name = nil)
        msp_data_sources(module_name).map(&:first)
      end

      def itsm_user_model_datasource_ids(_module_name = nil)
        []
      end

      def msp_user_model_datasource_ids(module_name = nil)
        msp_data_sources(module_name).filter_map { |id, _, _, model, _| id if model == 'User' }
      end

      def itsm_dept_loc_datasource_id(_module_name = nil)
        []
      end

      def msp_dept_loc_datasource_id(module_name = nil)
        msp_data_sources(module_name).filter_map { |id, _, _, model, _| id if model == 'Itil::Department' || model == 'Cmdb::Location' }
      end

      def itsm_data_sources(_module_name = nil)
        LookupFields::Constants::DATA_SOURCES
      end

      def itsm_itam_data_sources(_module_name = nil)
        LookupFields::Constants::ITAM_DATA_SOURCES
      end

      def msp_data_sources(module_name = nil)
        entries = [
          [1, :locations, [], 'Cmdb::Location', :cmdb_locations, :cmdb_locations],
          [2, :requesters, %i(requester_group_id), 'User', :requesters, :associated_users],
          [3, :agents, %i(agent_group_id), 'User', :users, :global_agents],
          [5, :all_users, [], 'User', :users, :associated_users],
          [6, :departments, [], 'Itil::Department', :departments, :departments],
        ]
        entries.each { |e| e[2] = ADDITIONAL_FIELDS + e[2] if module_name.eql?('service_catalog') && USER_FIELDS.include?(e[1]) }
      end

      # Eg: {2 => :associated_users}
      def itsm_data_source_by_model(_module_name = nil)
        Hash[itsm_data_sources.map { |i| [i[0], i[5]] }].freeze
      end

      # Eg: {2 => :associated_users}
      def msp_data_source_by_model(module_name = nil)
        Hash[msp_data_sources(module_name).map { |i| [i[0], i[5]] }].freeze
      end

      def itsm_data_sources_without_assets(_module_name = nil)
        LookupFields::Constants::DATA_SOURCES_WITHOUT_ASSETS
      end

      def msp_data_sources_without_assets(module_name = nil)
        msp_data_sources(module_name)
      end

      def itsm_disabled_global_field(field, current_ws)
        (field.workspace.try(:global_workspace?) || field.field_type.eql?('default_workspace')) && !current_ws.try(:global_workspace?) && !Account.current.workspaces.single_workspace_mode
      end

      def msp_disabled_global_field(field, current_ws)
        (field.workspace.try(:global_workspace?) && !current_ws.try(:global_workspace?)) || field.field_type.eql?('default_workspace')
      end

      def itsm_workspace_for_agent_field(workspace)
        workspace
      end

      def msp_workspace_for_agent_field(workspace)
        Account.current.msp_client_acl? ? workspace : Account.current.global_workspace_from_cache
      end

      def msp_ticket_template_field_visibility(field)
        field_type_sym = field.field_type.to_sym

        # Early return if field type is not in invisible_fields list
        return nil unless msp_invisible_fields.key?(field_type_sym)

        field_config = msp_invisible_fields[field_type_sym]

        # Handle exceptions for lookup fields
        if field_config[:exceptions].present? && %w[custom_lookup custom_multi_lookup].include?(field.field_type)
          return false if matches_exception?(field, field_config[:exceptions])
        end

        # Check visibility rules in priority order
        return field_config[:all] if field_config[:all]
        # Early return for global workspace rule - check CURRENT workspace, not field's workspace
        # For non-global workspaces, show the field (default nil if the condition fails, this means field is visible)
        field_config[:global] if field_config[:global] && ::Workspace.current.try(:global_workspace?)

        # Default case - no visibility rules applied
      end

      def matches_exception?(field, exceptions)
        exceptions.any? do |exception|
          exception[:field_option_key] == 'data_source' &&
            field.data_source == exception[:field_option_value]
        end
      end

      def itsm_ticket_template_field_visibility(_field); end

      def msp_invisible_fields
        @msp_invisible_fields ||= {
          default_department: {
            global: true,   # Hide in global workspace
            all: false      # Don't hide in all workspaces
          },
          custom_lookup: {
            global: true,   # Hide in global workspace
            all: false,     # Don't hide in all workspaces
            exceptions: [   # Don't hide if these conditions are met
              {
                field_option_key: 'data_source',
                field_option_value: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:agents]
              }
            ]
          },
          custom_multi_lookup: {
            global: true,   # Hide in global workspace
            all: false,     # Don't hide in all workspaces
            exceptions: [   # Don't hide if these conditions are met
              {
                field_option_key: 'data_source',
                field_option_value: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:agents]
              }
            ]
          }
        }.freeze
      end

      def itsm_ticket_template_visibility_text
        if ::Workspace.multi_workspace_mode?
          I18n.t('ticket_templates.visibility.all_agents_in_ws', ws_name: ::Workspace.current.name)
        else
          I18n.t('ticket_templates.visibility.all_agents')
        end
      end

      def msp_ticket_template_visibility_text
        I18n.t('ticket_templates.visibility.all_agents')
      end
    end
  end
end

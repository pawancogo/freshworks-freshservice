# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module Autocomplete
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private

      def allowed_keys
        @allowed_keys ||= %i[workspace_status user_join_condition department_context requester_context autocomplete_fields].freeze
      end

      def itsm_workspace_status(hash, user_filter, workspace_id)
        hash
      end

      def msp_workspace_status(hash, user_filter, workspace_id)
        return hash if workspace_id.present?
        if user_filter
          fq = Search::Fql.new('belongs_to_workspace_statuses', ::Workspace::ACTIVE_STATE)
        else
          fq = Search::Fql.new('workspace_status', ::Workspace::ACTIVE_STATE)
        end
        fql = Search::Fql.create_from_query(fq).to_s
        hash[:freshquery].nil? ? hash[:freshquery] = "#{fql}" : hash[:freshquery] << " and #{fql}"
        hash
      end

      def itsm_user_join_condition(join_workspace_users = false)
        nil
      end

      def msp_user_join_condition(join_workspace_users = false)
        @workspace_users_join ||= "  INNER JOIN workspace_users on workspace_users.account_id = users.account_id and workspace_users.user_id = users.id"
        @workspace_join ||= " INNER JOIN workspaces on workspace_users.workspace_id = workspaces.display_id and workspaces.state = #{::Workspace::ACTIVE_STATE}"
        join_workspace_users ? "#{@workspace_users_join}#{@workspace_join}" : @workspace_join
      end

      def itsm_autocomplete_fields(_module_name, persona = nil)
        base = %w(department_id)
        extra =
          case persona
          when :itam_assets
            %w(type_id)
          when :itam_business_services
            %w(application_type_id)
          when :itam_devices
            %w(physicalsubtype_id)
          else
            []
          end

        base + extra
      end

      def msp_autocomplete_fields(module_name, persona = nil)
        module_name.eql?('service_catalog') ? %w(department_id location_id requester_group_id) : %w(department_id)
      end

      def itsm_department_context
        :departments_auto_complete
      end

      def msp_department_context
        :full_text_search
      end
      alias_method :msp_requester_context, :msp_department_context

      def itsm_requester_context
        :requester_autocomplete
      end
    end
  end
end

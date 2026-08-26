# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module RequesterGroup
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private

      def allowed_keys
        @allowed_keys ||= %i[filterable_workspace_ids field_condition_allowed? filter_component_choices filtered_requester_groups].freeze
      end

      def msp_filterable_workspace_ids(workspace_ids)
        return unless workspace_ids
        workspace_ids + [::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
      end

      def itsm_filterable_workspace_ids(_workspace_ids)
        @itsm_workspaces ||= ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      end

      def msp_field_condition_allowed?(field)
        ::Workspace.current.global_workspace? ? msp_global_fields.include?(field) : msp_local_fields.include?(field)
      end

      def itsm_field_condition_allowed?(field)
        itsm_global_fields.include?(field)
      end

      def itsm_global_fields
        @itsm_global_fields ||= %w(departments location reporting_manager_id).freeze
      end

      def msp_global_fields
        @msp_global_fields ||= %w(belongs_to_workspace_ids).freeze
      end

      def msp_local_fields
        @msp_local_fields ||= %w(departments location reporting_manager_id).freeze
      end

      def msp_filtered_requester_groups(query)
        ::Account.current.requester_groups.includes(:workspace).where('itil_requester_groups.name like ? OR workspaces.name like ?', "%#{query}%", "%#{query}%")
      end

      def itsm_filtered_requester_groups(query)
        ::Account.current.requester_groups.includes(:workspace).where('itil_requester_groups.name like ?', "%#{query}%")
      end

      def itsm_filter_component_choices
        Account.current.requester_groups.select(:id, :name).each_with_object({}) do |requester_group, requester_group_hash|
          requester_group_hash[requester_group.id] = CGI.unescapeHTML(requester_group.name)
        end
      end

      def msp_filter_component_choices
        {}
      end
    end
  end
end

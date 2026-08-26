# frozen_string_literal: true

module InstanceManagement
  module Modules
    class ChangeAnalysisFieldConfiguration < ChangeFieldConfiguration
      def scoper
        Itil::ChangeAnalysisField.where(account_id: Account.current.id, workspace_id: Workspace.current.display_id)
      end

      def post_import_changes
        clear_change_planning_fields_cache
        Workspace.current.clear_change_planning_fields_from_cache
        Workspace.current.init_configuration_cache
        Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Itil::ChangeAnalysisField', workspace_id: Workspace.current.display_id)
      end

      private

      def import_class
        InstanceManagement::Modules::Utils::ChangeAnalysisFieldImporter
      end

      def module_type
        :change_planning
      end

      def construct_hyperlink(model)
        "/ws/#{model.workspace_id}/admin/form_fields/change#change_fields"
      end

      def fallback_url(workspace_id)
        "/ws/#{workspace_id}/admin/form_fields/change#change_fields"
      end
    end
  end
end

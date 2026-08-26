# frozen_string_literal: true

module InstanceManagement
  module Core
    require 'hashdiff'
    class WsDataImporter < DataImporter
      def perform(current_attempt = ATTEMPT[1])
        config_set.target_workspace.make_current
        init_workspace_configuration_cache
        bs_template_ws = config_set.target_workspace.business_workspace?
        Time.use_zone(ApiConstants::UTC) do
          filtered_local_module_order.each do |module_type, module_config|
            next if bs_template_ws && InstanceManagement::InstanceModulesConfiguration.instance_configurations[module_type][:non_bs_template]
            import_module(config_set.source_workspace, module_type, module_config[:remote]) # WS-Tools: need to change target workspace on config set item
          end
          update_config_set_status
        end
      end

      private

      def init_workspace_configuration_cache
        workspace_api_names = Account.current.config_sets.first.config_set_items.map(&:workspace_api_name)
        workspace_api_names << Account.current.global_workspace_from_cache.api_name
        workspace_api_names.compact.uniq.each do |ws_api_name|
          workspace = Account.current.workspaces_from_cache.find { |ws| ws.api_name.eql?(ws_api_name) }
          workspace&.init_configuration_cache
        end
      end
    end
  end
end

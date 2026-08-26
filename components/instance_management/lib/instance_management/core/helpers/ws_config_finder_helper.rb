# frozen_string_literal: true
module InstanceManagement
  module Core
    module Helpers
      module WsConfigFinderHelper
        private

        def get_available_configurations_in_target(configurations, config_set)
          configs = fetch_configurations(configurations, config_set.source_account, config_set.target_workspace, :target)
          available_configs = configs.compact.map do |config|
            [config.module_type, config.entity_api_name] unless config.module_type.eql?('AgentGroupConfiguration')
            [
              config.module_type,
              config.entity_api_name.gsub('_' + config_set.target_workspace.api_name, '')
            ]
          end
          available_configs
        end

        def fetch_configurations(items, account, workspace, fetch_for = :source)
          query_string = query_to_search(items, workspace, fetch_for)
          account.instance_configurations.where("(module_type,entity_api_name,workspace_api_name) in (#{query_string})")
        end

        def query_to_search(items, workspace, fetch_for = :source)
          items.compact.map { |item| "('#{item.module_type}', '#{item_api_name(item, workspace, fetch_for)}', '#{workspace_api_name(item, workspace)}')" }.join(',')
        end

        def configuration_key(data)
          "#{data.module_type}|#{data.entity_api_name}"
        end

        def workspace_api_name(item, workspace)
          global_ws_api_name = Account.current.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).api_name
          item.workspace_api_name.eql?(global_ws_api_name) ? global_ws_api_name : workspace.api_name
        end

        def item_api_name(item, workspace, fetch_for)
          return item.entity_api_name unless fetch_for.eql?(:target) && item.module_type.eql?('AgentGroupConfiguration')
          item.entity_api_name + '_' + workspace.api_name
        end
      end
    end
  end
end

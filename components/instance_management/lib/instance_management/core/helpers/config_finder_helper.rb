# frozen_string_literal: true
module InstanceManagement
  module Core
    module Helpers
      module ConfigFinderHelper
        BATCH_SIZE_FOR_DEPENDENCY_CALC = 250

        private

        def find_config_set(config_set_id)
          InstanceManagement::ConfigSet.find_by(id: config_set_id)
        end

        def reset_environment
          Account.reset_current_account
        end

        def configurations_to_set(configurations)
          configurations.map { |data| configuration_key(data) }.to_set
        end

        def configuration_key(data)
          "#{data.module_type}|#{data.entity_api_name}|#{data.workspace_api_name}"
        end

        def get_available_configurations_in_target(configurations, target_account_id)
          Sharding.select_shard_of(target_account_id) do
            account = Account.fetch_by_id(target_account_id).make_current
            configs = fetch_configurations(configurations, account)
            available_configs = configs.compact.pluck(:module_type, :entity_api_name, :workspace_api_name)
            available_configs
          ensure
            reset_environment
          end
        end

        def fetch_configurations(items, account)
          query_string = query_to_search(items)
          account.instance_configurations.where("(module_type,entity_api_name,workspace_api_name) in (#{query_string})")
        end

        def query_to_search(items)
          items.compact.map { |item| "('#{item.module_type}', '#{item.entity_api_name}', '#{item.workspace_api_name}')" }.join(',')
        end
      end
    end
  end
end

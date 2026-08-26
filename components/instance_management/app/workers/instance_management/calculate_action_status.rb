# frozen_string_literal: true

module InstanceManagement
  class CalculateActionStatus < BaseWorker
    sidekiq_options queue: :im_sandbox, retry: 3
    include InstanceManagement::Core::Helpers::ConfigFinderHelper

    def perform(args)
      ActsAsTenant.current_tenant = Account.current
      config_set = find_config_set(args[:config_set_id])
      reset_dependency(config_set)
      compute_action_status(config_set)
      config_set.action_status = { status: 'action_status_completed' }
    rescue => exception
      log_error(exception)
      config_set.action_status = { status: 'action_status_failed', comments: exception.message.to_s }
    end

    private

    def reset_dependency(config_set, batch_size: 1000)
      config_set.dependent_config_set_items.in_batches(of: batch_size) do |items_batch|
        items_batch.update_all(dependency: 0)
      end
    end

    def compute_action_status(config_set)
      all_configurations = fetch_configurations(config_set.config_set_items, Account.current)

      all_configurations.each_slice(BATCH_SIZE_FOR_DEPENDENCY_CALC) do |batch_configurations|
        available_configurations = get_available_configurations_in_target(batch_configurations, config_set.target_account_id)
        Account.fetch_by_id(config_set.source_account_id).make_current
        update_action_status(config_set, batch_configurations, available_configurations)
      end
    end

    def update_action_status(config_set, all_configurations, available_configurations)
      result = action_state_of_configurations(available_configurations, all_configurations)

      update_config_items(config_set, result[:included], :updation) if result[:included].present?
      update_config_items(config_set, result[:not_included], :addition) if result[:not_included].present?
    end

    def update_config_items(config_set, configurations, action_type)
      config_items = fetch_items_from_configurations(config_set, configurations, Account.current.id)
      config_items.update_all(action_type: InstanceManagement::ConfigSetItem.action_types[action_type])
    end

    def action_state_of_configurations(available_configurations, all_configurations)
      available_configuration_set = available_configurations.map { |config| config.join('|') }.to_set
      included_data = all_configurations.select { |data| available_configuration_set.include?(configuration_key(data)) }
      not_included_data = all_configurations - included_data

      { included: included_data, not_included: not_included_data }
    end

    def fetch_items_from_configurations(config_set, configurations, account_id)
      query_values = query_to_search(configurations)

      config_set.config_set_items.where("(module_type, entity_api_name, workspace_api_name) IN (#{query_values})")
    end

    def log_error(exception)
      Rails.logger.info("Error while calculating action status - #{exception.message} - #{exception.backtrace}")
    end
  end
end

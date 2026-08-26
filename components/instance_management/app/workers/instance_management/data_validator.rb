# frozen_string_literal: true

##
# This module manages the validation of data consistency between production and sandbox environments.
# It provides methods to compare data models and ensure data integrity during the sandbox account creations
# The `DataValidator` class extends `BaseWorker` and utilizes Sidekiq for background job processing.
#
# This class performs two main tasks:
# 1. Ensures that workspace API names are consistent between production and sandbox environments.
# 2. Compares production and sandbox data to find any differences.
# 3. Sends notifications based on the action type (e.g., inline or alert).
# 4. Update diff status in sandbox cloned instance

# NOTE
# 1. This worker will compare data taking source data during creation time alone and sandbox current data
#
# The class is customizable in terms of the models and attributes to validate/compare, allowing
# flexibility in manual and automatic enqueuing.

# USAGE:
# In case of Inline Notification - SidekiqWorker.enqueue(InstanceManagement::DataValidator, {account_id: account_id, sandbox_account_id: sandbox_account_id, acts_as_tenant: true, action: :inline})
# In case of Alert (SNS) Notification - SidekiqWorker.enqueue(InstanceManagement::DataValidator, {account_id: account_id, sandbox_account_id: sandbox_account_id, acts_as_tenant: true, action: :alert})
# In case of Async Notification - SidekiqWorker.enqueue(InstanceManagement::DataValidator, {account_id: account_id, sandbox_account_id: sandbox_account_id, acts_as_tenant: true, action: :async})
# To check inline - eg:: InstanceManagement::DataValidator.new.perform({account_id: 630011314, sandbox_account_id: 630012065, acts_as_tenant: true, action: :inline})

module InstanceManagement
  class DataValidator < BaseWorker
    include InstanceManagement::Helper::DataValidatorUtility
    sidekiq_options queue: :im_data_validation

    attr_reader :source_account_id, :sandbox_account_id, :workspace_api_names, :module_types, :config_set, :action, :validator_result, :im_api_name_migrated

    def perform(args)
      begin
        initialize_attributes(args)
        Rails.logger.info('DATA_VALIDATOR_STOPPED - Data validator can not run for same account') and return unless valid_request?
        data_diff_validator
        update_data_diff_status
        return if validator_result.blank?
        store_validator_result
        # safe_send("#{action}_notifier")
      rescue => e
        handle_exception(exception: e, type: nil)
      ensure
        # Config set will be nil for same account and hence cleanup_dump_files will throw exception
        return if config_set.blank?
        cleanup_dump_files(config_set)
      end
    end

    private

    def initialize_attributes(args)
      @source_account_id = Account.current.id
      @sandbox_account_id = args[:sandbox_account_id]
      @action = args[:action]
      @im_api_name_migrated = Account.current.account_additional_settings.additional_settings[:im_apiname_repopulation].eql?('completed')
      @validator_result = Hash.new { |h, k| h[k] = Hash.new(&h.default_proc) }
    end

    def valid_request?
      source_account_id != sandbox_account_id && !data_diff_present?
    end

    # Main data diff calculator method
    def data_diff_validator
      Sharding.run_on_replica do
        update_diff_calculation_status
        validate_workspace_api_names
        return if validator_result.present?
        Rails.logger.info "[Im_Data_Diff] prod_workspace_api_names:: #{workspace_api_names.inspect}"
        validate_workspace_data
      end
    end

    # Validate workspace API names between production and sandbox environments
    def validate_workspace_api_names
      workspace_api_name_diff = []
      @workspace_api_names = Account.current.workspaces_from_cache.pluck(:api_name)
      Rails.logger.info "[Im_Data_Diff] prod_workspace_api_names:: #{workspace_api_names.inspect}"
      InstanceManagement::Helper::SwitchAccount.switch_account_and_run(sandbox_account_id) do |_original_account, switched_account|
        sandbox_workspace_api_names = switched_account.workspaces_from_cache.pluck(:api_name)
        workspace_api_name_diff << sandbox_workspace_api_names - workspace_api_names
        workspace_api_name_diff << workspace_api_names.dup - sandbox_workspace_api_names
        validator_result[:workspace_api_name] = workspace_api_name_diff.flatten if workspace_api_name_diff.flatten.present?
      end
    end

    # Validate each workspace data between production and sandbox environments
    def validate_workspace_data
      @config_set = Account.current.config_sets.find_by(operation_context: InstanceManagement::ConfigSet.operation_contexts[:clone_account], target_account_id: sandbox_account_id)
      download_dump_and_extract(config_set)
      @module_types = config_set.config_set_items.pluck(:module_type).uniq
      failed_export_config_items
      Rails.logger.info "[Im_Data_Diff] exported_module_type:: #{module_types.inspect}"
      compare_sandbox_data
    end

    # Switching to sandboox to compare export hash
    def compare_sandbox_data
      InstanceManagement::Helper::SwitchAccount.switch_account_and_run(sandbox_account_id) do |_original_account, _switched_account|
        Rails.logger.info "[Im_Data_Diff] switched to sandbox account :: #{Account.current}"
        module_types.each do |module_type|
          next if module_type == 'AccountAdditionalConfiguration'
          Rails.logger.info "[Im_Data_Diff] Fetching data for module_type :: #{module_type.inspect}"
          workspace_api_names.each do |workspace_api_name|
            Rails.logger.info "[Im_Data_Diff] switched to workspace :: #{workspace_api_name.inspect}"
            Account.current.workspaces_from_cache.find_by(api_name: workspace_api_name).make_current
            compare_module_data(workspace_api_name, module_type)
          end
        end
      end
    end

    def compare_module_data(workspace_api_name, module_type)
      data_diff = Hash.new { |h, k| h[k] = Hash.new(&h.default_proc) }
      model_class = get_module_handler(module_type)
      items = model_class.scoper

      # Iterate over files and collect differences
      folder_path(workspace_api_name, module_type).each_child do |file_path|
        next unless valid_json_file?(file_path) # Skip if it's not a JSON file

        prod_data = read_production_data(file_path)
        api_name = extract_api_name(file_path)

        diff = compare_with_sandbox(workspace_api_name, model_class, api_name, prod_data, items)

        data_diff[workspace_api_name][module_type][api_name] = diff if diff.present?
      end if validate_folder_path(workspace_api_name, module_type)

      # Merge differences into validator_result if any were found
      validator_result.merge!(data_diff) unless data_diff.empty?
    end

    # Compare production data with sandbox data and return differences
    def compare_with_sandbox(workspace_api_name, model_class, api_name, prod_data, items)
      model_class_name, sandbox_data = fetch_sandbox_export_hash(workspace_api_name, model_class, api_name, items)
      find_differences(prod_data, sandbox_data, model_class_name)
    end

    def update_data_diff_status
      cloned_instance = Account.current.cloned_instances.find_by(cloned_account_id: sandbox_account_id, status: [InstanceManagement::ClonedInstance.statuses[:completed], InstanceManagement::ClonedInstance.statuses[:account_created], InstanceManagement::ClonedInstance.statuses[:meta_in_progress]])
      Rails.logger.info "[Im_Data_Diff] Updating status for cloned_instance:: #{cloned_instance.inspect}"
      cloned_instance.additional_data ||= {}
      cloned_instance.additional_data[:data_diff_error] = validator_result.present?
      # using sneaky save to avoid callback
      cloned_instance.update_columns(additional_data: cloned_instance.additional_data)
      BaseRedis.remove_key(diff_status_tracker)
    end
  end
end

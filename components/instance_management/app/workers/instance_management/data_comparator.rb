# frozen_string_literal: true
# rubocop:disable all
# :nocov:

# This script compares the configuration labels between production and sandbox environments for various module types in a workspace.
# It iterates through the global and local workspaces, retrieves the configuration items for each module type, and stores the configuration labels in a nested hash.
# The script then compares the labels between the production and sandbox environments and identifies any discrepancies.
# The discrepancies are stored in two separate hashes: `prod_to_sandbox` and `sandbox_to_prod`.
#
# The script performs the following steps:
# 1. Sets the current account and workspace to the global workspace for production.
# 2. Iterates through the global and local workspaces, retrieving configuration items for each module type and storing their labels in the `api_name_compare` hash.
# 3. Sets the current account and workspace to the global workspace for sandbox.
# 4. Repeats the process of retrieving configuration items and storing their labels in the `api_name_compare` hash for the sandbox environment.
# 5. Compares the labels between the production and sandbox environments and stores any discrepancies in the `prod_to_sandbox` and `sandbox_to_prod` hashes.
#
# Usage:: InstanceManagement::DataComparator.new.perform({account_id: 630011314, sandbox_account_id: 630012073})

module InstanceManagement
  class DataComparator < BaseWorker
    include InstanceManagement::Helper::DataComparatorUtil
    include InstanceManagement::InstanceConfigurationHelper
    sidekiq_options queue: :im_data_validation

    attr_reader :api_name_compare, :corrupted_api_name, :missing_ins_config, :ins_config_compare, :prod_api_names, :sandbox_api_names, :source_account_id, :sandbox_account_id

    def perform(args)
      begin
        initialize_args(args)
        Rails.logger.info('DATA_COMPARATOR_STOPPED - Data comparator not supported or already done') and return unless valid_request?
        Sharding.run_on_replica do
          prod_api_names
          sandbox_api_names
          clean_result_hash
          compare_result_hash
        end

        store_result
        # send_result
      rescue => e
        handle_exception(e)
      end
    end

    private

    def initialize_args(args = {})
      @api_name_compare = Hash.new { |h, k| h[k] = Hash.new(&h.default_proc) }
      @ins_config_compare = Hash.new { |h, k| h[k] = Hash.new(&h.default_proc) }
      @missing_ins_config = Hash.new { |h, k| h[k] = (k == :missing_configs || k == :invalid_child_config || k == :duplicate_configuration) ? [] : Hash.new(&h.default_proc) }
      @corrupted_api_name = Hash.new { |h, k| h[k] = (k == :api_name_taken || k == :blank_api_name ) ? [] : Hash.new(&h.default_proc) }
      @source_account_id = Account.current.id
      @sandbox_account_id = args[:sandbox_account_id]
    end

    def valid_request?
      source_account_id != sandbox_account_id && !result_present?
    end

    def clean_result_hash
      remove_empty_hashes(api_name_compare)
      remove_empty_hashes(ins_config_compare)
      remove_empty_hashes(missing_ins_config)
      remove_empty_hashes(corrupted_api_name)
    end

    def compare_result_hash
      api_name_compare[:prod_to_sandbox] = compare_api_names(:prod, :sandbox)
      api_name_compare[:sandbox_to_prod] = compare_api_names(:sandbox, :prod)
      ins_config_compare[:prod_to_sandbox] = compare_ins_config(:prod, :sandbox)
      ins_config_compare[:sandbox_to_prod] = compare_ins_config(:sandbox, :prod)
    end

    def prod_api_names
      local_modules_api_name
      global_modules_api_name
    end

    def sandbox_api_names
      InstanceManagement::Helper::SwitchAccount.switch_account_and_run(sandbox_account_id) do |_original_account, _switched_account|
        local_modules_api_name
        global_modules_api_name
      end
    end

    def local_modules_api_name
      Account.current.workspaces_from_cache.each do |workspace|
        next if workspace.global_workspace?
        workspace.make_current
        filtered_local_module_order.each do |module_type, module_config_data|
          next if module_type == 'WorkspacePermissionConfiguration' || is_remote_module?(module_type)
          model_class = get_module_handler(module_type)
          if module_type.in?(formserv_modules)
            process_modules_api_name(model_class.safe_send(:service_form), module_type)
          else
            items = model_class.scoper
            if items.is_a?(Array)
              items.each_slice(100) do |batch|
                process_modules_api_name(batch, module_type)
              end
            else
              items.find_in_batches(batch_size: 100) do |batch|
                process_modules_api_name(batch, module_type)
              end
            end
          end
        end
      end
    end

    def global_modules_api_name
      Account.current.global_workspace_from_cache.make_current
      filtered_global_module_order.each do |module_type, module_config_data|
        next if module_type == 'AccountAdditionalConfiguration' || module_type == 'WorkspacePermissionConfiguration' || is_remote_module?(module_type)
        model_class = get_module_handler(module_type)
        if module_type.in?(formserv_modules)
          process_modules_api_name(model_class.safe_send(:service_form), module_type)
        else
          items = model_class.scoper
          if items.is_a?(Array)
            items.each_slice(100) do |batch|
              process_modules_api_name(batch, module_type)
            end
          else
            items.find_in_batches(batch_size: 100) do |batch|
              process_modules_api_name(batch, module_type)
            end
          end
        end
      end
    end

    def process_modules_api_name(items, module_type)
      if module_type == 'BusinessObjectConfiguration'
        business_object_api_name(items)
      elsif module_type == 'TicketFieldConfiguration' || module_type == 'ChangeFieldConfiguration' || module_type == 'ReleaseFieldConfiguration' || module_type == 'ProblemFieldConfiguration'
        fields_api_name(items)
        status_api_name(module_type, items)
        source_api_name(module_type, items)
      elsif module_type == 'CatalogItemConfiguration'
        formserv_api_name(items, module_type)
      elsif module_type.in?(formserv_modules)
        service_form_api_name(items)
      else
        items.each do |item|
          update_api_name_result(item)
        end
      end
    end
  end
end

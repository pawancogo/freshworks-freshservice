# frozen_string_literal: true
# :nocov:

module InstanceManagement
  module Helper
    module DataValidatorUtility
      include InstanceManagement::Core::Helpers::StorageHelper
      include InstanceManagement::Constants

      # A hash defining the attributes that should be ignored during data comparison for specific models.
      # This can be overridden when enqueuing a manual job.
      #
      # Example:
      # IGNORABLE_ATTRIBUTES = { 'User' => {base_key: [:access_token] } }
      IGNORABLE_ATTRIBUTES = {
        'DocumentTemplate' => { base_key: [], attachment: [:content_path] },
        'Cmdb::CiType' => { base_key: [:name, :ref_id] },
        'Cmdb::CiTypeField' => { base_key: [:name, :column_name] },
        'Helpdesk::TicketField' => { base_key: [:column_name] },
        'Itil::ItTaskFormField' => { base_key: [:column_name], field_options: [:im_api_name] },
        'DepartmentFormField' => { base_key: [:column_name] },
        'ContactField' => { base_key: [:column_name] },
        'Itil::ChangeField' => { base_key: [:column_name] },
        'Itil::ChangeAnalysisField' => { base_key: [:column_name] },
        'Itil::ProblemField' => { base_key: [:column_name] },
        'Itil::ReleaseField' => { base_key: [:column_name] },
        'Catalog::Item' => {
          base_key: [:description],
          fields: [:name, :column_name],
          icon: [:content_path]
        },
        'Workflow::WfBase' => { base_key: [:last_updated_user_id, :parent_id] },
        'BusinessRule' => { base_key: [], rule_data: [:column_name] },
        'Itil::BusinessObject' => { base_key: [], form_options: [:workspace_id] },
        'StateMachine::StateFlow' => { base_key: [:parent_id, :last_updated_user] }
      }

      # Hash diff format - workflow :
      # [["~", "child_workflow.events[2].nodes[0].data.all[0].name_module_type", "LegoFieldConfiguration", :LegoFieldConfiguration], ["~", "child_workflow.events[2].nodes[0].data.evaluate_on", 1000013564, 1000014539]]
      IGNORABLE_PATTERNS = {
        'Cmdb::CiTypeField' => [
          /^levels\[\d+\]\.name$/
        ],
        'Catalog::Item' => [
          /^fields\[\d+\]\.fields\[\d+\]\.name$/,
          /^fields\[\d+\]\.fields\[\d+\]\.fields\[\d+\]\.name$/,
          /^fields\[\d+\]\.fields\[\d+\]\.fields\[\d+\]\.fields\[\d+\]\.name$/,
          /^fields\[\d+\]\.field_options.bo_id$/,
          /^fields\[\d+\]\.fields\[\d+\]\.field_options.bo_id$/,
          /^fields\[\d+\]\.field_options.data_source$/,
          /^fields\[\d+\]\.fields\[\d+\]\.field_options.data_source$/,
          /^fields\[\d+\]\.choices\[\d+\]\.id$/,
          /^fields\[\d+\]\.fields\[\d+\]\.choices\[\d+\]\.id$/,
          /^fields\[\d+\]\.fields\[\d+\]\.fields\[\d+\]\.choices\[\d+\]\.id$/,
          /^fields\[\d+\]\.fields\[\d+\]\.fields\[\d+\]\.fields\[\d+\]\.choices\[\d+\]\.id$/,
          /^fields\[\d+\]\.fields\[\d+\]\.column_name$/,
          /^fields\[\d+\]\.fields\[\d+\]\.fields\[\d+\]\.column_name$/,
          /^fields\[\d+\]\.fields\[\d+\]\.fields\[\d+\]\.fields\[\d+\]\.column_name$/,
          /^fields\[\d+\]\.choices\[\d+\]\.dependent_ids.field\[\d+\]$/,
          /^fields\[\d+\]\.field_options.section_info\[\d+\]\.sectionFields\[\d+\]$/
        ],
        'Workflow::WfBase' => [
          /^child_workflow.events\[\d+\]\.nodes\[\d+\]\.data.evaluate_on$/,
          /^events\[\d+\]\.nodes\[\d+\]\.data.evaluate_on$/,
          /^child_workflow.last_updated_user_id$/
        ]
      }

      private

      # Logs the validation result for inline notifications
      def inline_notifier
        Rails.logger.info("[Im_Data_Diff] validator_result:: #{validator_result.inspect}")
        return validator_result
      end

      # Sends an SNS alert notification with the validation result
      def alert_notifier
        subject = "IM Data Comparison for [#{PodConfig['CURRENT_REGION']}] account_id: #{source_account_id} -  sandbox_account_id: #{sandbox_account_id}"
        DevNotification.publish(SNS['im_data_comparison_topic'], subject, format_validator_result)
      end

      def format_validator_result
        result = "new_api_name_migrated? :: #{im_api_name_migrated}\n\n"

        result += "Affected Records:: \n #{summarized_validator_result}\n\n\n"
        result += "Overall Data Diff Result Link:: \n #{data_diff_export_path}"
        result
      end

      def summarized_validator_result
        affected_records = Hash.new { |h, k| h[k] = Hash.new(&h.default_proc) }
        validator_result.each do |outer_key, inner_hash|
          inner_hash.each do |inner_key, value|
            value.each do |api_name, column|
              if column.is_a?(Hash)
                affected_records[outer_key][inner_key][api_name] = column.keys
              else
                affected_records[outer_key][inner_key][api_name] = column
              end
            end
          end
        end
        affected_records
      end

      def data_diff_export_path
        options = { expires_in: 7.days.to_i, :secure => true, 'response_content_type' => 'application/octet-stream'}

        config_set ||= Account.current.config_sets.find_by(operation_context: InstanceManagement::ConfigSet.operation_contexts[:clone_account], target_account_id: sandbox_account_id)
        file_path = "#{config_set.export_path}/data_diff_error.json"
        url = CloudAdapter::Storage.url_for(file_path, S3_CONFIG[:itil_bucket], options)
        url
      end

      # To read data from S3
      # diff_data = CloudAdapter::Storage.read(file_path, S3_CONFIG[:itil_bucket])
      # diff_data = JSON.parse(diff_data)
      def store_validator_result
        config_set ||= Account.current.config_sets.find_by(operation_context: InstanceManagement::ConfigSet.operation_contexts[:clone_account], target_account_id: sandbox_account_id)
        file_path = "#{config_set.export_path}/data_diff_error.json"
        CloudAdapter::Storage.store(file_path, validator_result.to_json, S3_CONFIG[:itil_bucket])
      end

      # This is util method can be used to read validator_result from S3
      def read_validator_result
        if Account.current.im_sandbox?
          config_set = Account.current.config_sets.find_by(operation_type: InstanceManagement::ConfigSet.operation_types[:import_set], operation_context: InstanceManagement::ConfigSet.operation_contexts[:clone_account])
          file_path = "#{config_set.path}/data_diff_error.json"
        else
          config_set = Account.current.config_sets.find_by(target_account_id: sandbox_account_id, operation_type: InstanceManagement::ConfigSet.operation_types[:export_set], operation_context: InstanceManagement::ConfigSet.operation_contexts[:clone_account])
          file_path = "#{config_set.export_path}/data_diff_error.json"
        end
        diff_data = CloudAdapter::Storage.read(file_path, S3_CONFIG[:itil_bucket])
        diff_data = JSON.parse(diff_data)
        diff_data
      end

      def failed_export_config_items
        failed_config_set_items = config_set.config_set_items.where.not(status: InstanceManagement::ConfigSetItem.statuses[:completed])
        failed_config_set_items.each do |item|
          validator_result[item.workspace_api_name][item.module_type][item.entity_api_name] = :export_failed
        end
      end

      # Downloads and extracts a zipped data dump
      def download_dump_and_extract(config_set)
        folder_path = LOCAL_FOLDER_PATH.join(config_set.export_path)
        FileUtils.mkdir_p(folder_path)
        zip_file_path = "#{folder_path}/data.tar.gz"
        remote_zip_file_path = "#{config_set.export_path}/data.tar.gz"
        CloudAdapter::Storage.get_object(remote_zip_file_path, S3_CONFIG[:bucket]).get(response_target: zip_file_path)
        extract_zip_file(zip_file_path, folder_path)
      end

      # Retrieves the sandbox export hash for a given model class and API name
      def fetch_sandbox_export_hash(workspace_api_name, model_class, api_name, items)
        Rails.logger.info "[Im_Data_Diff] sandbox_current_worksapce #{Workspace.current.inspect}"
        if items.is_a?(Array)
          model = items.find { |m| api_name.eql?(m.api_name) }
        else
          model = items.find_by(api_name: api_name)
        end
        return [model.class.name, nil] if model.blank?
        begin
          exported_data = model_class.export(model)
        rescue => e
          exported_data = nil
          Rails.logger.info "Exception during IM Data validator for #{model.inspect}, exception:: #{e.message} #{e.backtrace}"
        end
        return [model.class.name, exported_data]
      end

      # Compares production and sandbox data, returning the differences
      def find_differences(prod_data, sandbox_data, model_class_name)
        prod_data = format_export_hash(prod_data, model_class_name)
        sandbox_data = format_export_hash(sandbox_data, model_class_name)
        format_hash_diff(prod_data, sandbox_data, model_class_name)
      end

      # Formats exported data by removing ignorable attributes and cleaning up the hash
      def format_export_hash(exported_data, model_class_name)
        return exported_data if exported_data.blank?
        Rails.logger.info "[Im_Data_Diff] model_class_name:: #{model_class_name}"
        exported_data = exported_data.deep_symbolize_keys
        keys_to_remove = IGNORABLE_ATTRIBUTES[model_class_name]
        exported_data = deep_remove_keys(exported_data, keys_to_remove)
        Rails.logger.info "[Im_Data_Diff] exported_data after deep_remove_keys:: #{exported_data.inspect}"
        exported_data = clean_hash(exported_data)
        Rails.logger.info "[Im_Data_Diff] exported_data after clean_hash:: #{exported_data.inspect}"
        exported_data
      end

      # Calculates the differences between the two data sets and processes them
      def format_hash_diff(prod_data, sandbox_data = {}, model_class_name)
        Rails.logger.info "[Im_Data_Diff] prod_data :: #{prod_data.inspect}"
        Rails.logger.info "[Im_Data_Diff] sandbox_data :: #{sandbox_data.inspect}"
        return :import_failed if sandbox_data.blank? and prod_data.present?
        return :export_failed if sandbox_data.blank? and prod_data.blank?
        diff = Hashdiff.diff(sort_hash_data(prod_data), sort_hash_data(sandbox_data), use_lcs: false)
        process_diff(model_class_name, diff)
      end

      # Processes the differences by ignoring irrelevant ones and formatting them for output
      def process_diff(model_class_name, diff)
        diff = ignore_differences(model_class_name, diff)
        diff = ignore_space_diffs(diff)
        final_result_diff(diff)
      end

      # Ignores differences based on patterns defined for each model class
      def ignore_differences(model_class_name, diff)
        patterns = IGNORABLE_PATTERNS[model_class_name]
        return diff if diff.blank? or patterns.blank?
        filtered_data = diff.reject do |entry|
          patterns.any? { |pattern| pattern.match?(entry[1]) }
        end
        filtered_data
      end

      def final_result_diff(output)
        result = Hash.new { |h, k| h[k] = Hash.new(&h.default_proc) }
        output.each do |diff|
          path = diff[1].split('.').map { |j| ((j =~ /((.*)\[(\d+)\])/) ? [Regexp.last_match[2], Regexp.last_match[3]] : j ) }.flatten
          pd = diff[2]
          sd = diff[3]
          result[path.join('->')] = [pd, sd]
        end

        result
      end

      def get_module_handler(module_type)
        return InstanceManagement::Core::ModuleFactory.get_handler(module_type)
      end

      # Handle exceptions
      def handle_exception(exception: nil, type: nil)
        BaseRedis.remove_key(diff_status_tracker)
        subject = "Exception during IM Data Comparison for [#{PodConfig['CURRENT_REGION']}] account_id: #{source_account_id} -  sandbox_account_id: #{sandbox_account_id}"
        DevNotification.publish(SNS['im_data_comparison_topic'], subject, "#{exception.message}\n\n #{exception.backtrace}")
        Rails.logger.error("Exception raised, type:: #{type}, exception:: #{exception.inspect} #{exception.backtrace}")
      end

      def ignore_space_diffs(diffs)
        return diffs if diffs.blank?
        diffs.reject do |diff|
          (diff[0] == '~' && normalize_string(diff[2]) == normalize_string(diff[3])) || (diff[2].blank? && diff[3].blank?)
        end
      end

      # Normalizes a string by removing unnecessary spaces and HTML entities
      def normalize_string(str)
        str = str.to_s
        input_str = str.gsub(/\s*(<[^>]+>)\s*/, '\1')
        input_str = input_str.gsub(/\u00A0/, ' ') # Replace non-breaking spaces with regular spaces
                           .gsub(/\s+|&nbsp;/, ' ') # Replace HTML non-breaking spaces with regular spaces
                           .gsub(/  /, ' ') # Replace HTML non-breaking spaces with regular spaces
                           .gsub(/&quot;/, '"') # Replace HTML quotes with regular quotes
                           .gsub(/>\s+</, '><') # Remove spaces between HTML tags
                           .gsub(/\s*(<[^>]+>)\s*/, '\1') # Remove spaces before and after HTML tags
                           .gsub(/'/, '"') # Replace single quotes with double quotes
                           .strip # Remove leading and trailing spaces
        CGI::unescapeHTML(input_str)
      end

      # Recursively removes specified keys from a hash
      def deep_remove_keys(hash_data, keys_to_remove)
        return hash_data if keys_to_remove.blank? or hash_data.blank?
        keys_to_remove.each do |k, v|
          next if v.blank?
          if v.is_a?(Hash)
            hash_data[k] = deep_remove_keys(hash_data[k], v)
          else
            process_key_value(hash_data, k, v)
          end
        end
        hash_data
      end

      # Helper to handle removing specific keys from hash values
      def process_key_value(hash_data, key, value)
        if key == :base_key
          hash_data.except!(*value)
        elsif hash_data[key].present?
          if hash_data[key].is_a?(Hash)
            hash_data[key].except!(*value)
          elsif hash_data[key].is_a?(Array)
            hash_data[key].each { |h_k| h_k.except!(*value) }
          else
            hash_data
          end
        end
      end

      # Sorts value of hash data recursively to avoid order diff in result
      # eg: requester_group members
      def sort_hash_data(hash_data)
        return hash_data if hash_data.blank?

        hash_data.each do |key, value|
          hash_data[key] = sort_value(value)
        end

        hash_data
      end

      def sort_value(value)
        if value.is_a?(Array)
          sort_array(value)
        else
          value
        end
      end

      def sort_array(array)
        return array unless array.first.is_a?(Array)
        array.map do |arr|
          sort_util(arr)
        end
      end

      def sort_util(arr)
        if arr.is_a?(Hash) || arr.any? { |elem| elem.is_a?(Hash) }
          arr
        elsif arr.all? { |elem| elem.is_a?(Integer) }
          arr.sort
        else
          arr.map(&:to_s).sort
        end
      end

      # Cleans a hash by removing empty values and nested empty hashes
      def clean_hash(hash_data)
        hash_data.each do |key, value|
          if value.is_a?(Hash)
            clean_hash(value)
            hash_data.delete(key) if value.empty?
          elsif value.blank?
            hash_data.delete(key)
          end
        end
      end

      # Check if the file is a valid JSON file
      def valid_json_file?(file_path)
        file_path.file? && file_path.extname == '.json'
      end

      # Read the production data from the file
      def read_production_data(file_path)
        JSON.parse(read_local(file_path), symbolize_names: true)
      end

      # Extract the API name from the file path (without extension)
      def extract_api_name(file_path)
        file_path.basename(file_path.extname).to_s
      end

      def folder_path(workspace_api_name, module_type)
        LOCAL_FOLDER_PATH.join("#{config_set.export_path}/#{workspace_api_name}/#{module_type}")
      end

      def validate_folder_path(workspace_api_name, module_type)
        path = folder_path(workspace_api_name, module_type)
        path.exist? && path.directory?
      end

      def update_diff_calculation_status(diff_status = :calculation_in_progress)
        BaseRedis.set_key(diff_status_tracker, diff_status)
      end

      def diff_status_tracker
        Redis::RedisKeys::IM_DATA_VALIDATOR % { account_id: "#{sandbox_account_id}_#{source_account_id}"}
      end

      def data_diff_present?
        return true if BaseRedis.get_key(diff_status_tracker).present?
        cloned_instance = Account.current.cloned_instances.find_by(cloned_account_id: sandbox_account_id, status: [InstanceManagement::ClonedInstance.statuses[:completed], InstanceManagement::ClonedInstance.statuses[:account_created], InstanceManagement::ClonedInstance.statuses[:meta_in_progress]])
        Rails.logger.info "[Im_Data_Diff] Diff status for cloned_instance:: #{cloned_instance.inspect}"
        cloned_instance.additional_data ||= {}
        cloned_instance.additional_data.key?('data_diff_error')
      end
    end
  end
end

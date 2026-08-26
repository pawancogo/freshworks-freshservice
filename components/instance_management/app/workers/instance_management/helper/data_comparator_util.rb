# frozen_string_literal: true
# rubocop:disable all
# :nocov:

module InstanceManagement
  module Helper
    module DataComparatorUtil
      include InstanceManagement::Constants

      attr_reader :api_name_compare, :corrupted_api_name, :missing_ins_config, :ins_config_compare, :prod_api_names, :sandbox_api_names, :source_account_id, :sandbox_account_id

      def formserv_modules
        InstanceManagement::InstanceModulesConfiguration.formserv_configurations.keys
      end

      def store_result
        update_status_in_cloned_instance
        store_result_in_s3
      end

      def result_present?
        cloned_instance = Account.current.cloned_instances.find_by(cloned_account_id: sandbox_account_id, status: [InstanceManagement::ClonedInstance.statuses[:completed], InstanceManagement::ClonedInstance.statuses[:account_created], InstanceManagement::ClonedInstance.statuses[:meta_in_progress]])
        cloned_instance.additional_data ||= {}
        cloned_instance.additional_data.key?('data_comparator_status')
      end

      def update_status_in_cloned_instance
        cloned_instance = Account.current.cloned_instances.find_by(cloned_account_id: sandbox_account_id, status: InstanceManagement::ClonedInstance.statuses[:completed])
        cloned_instance.additional_data ||= {}
        cloned_instance.additional_data[:data_comparator_status] = true
        cloned_instance.additional_data[:api_name_corrupted] = corrupted_api_name.present?
        cloned_instance.additional_data[:missing_configs] = missing_ins_config.present?
        cloned_instance.additional_data[:api_name_diff] = api_name_compare[:prod_to_sandbox].present? || api_name_compare[:sandbox_to_prod].present?
        cloned_instance.additional_data[:configuration_diff] = ins_config_compare[:prod_to_sandbox].present? || ins_config_compare[:sandbox_to_prod].present?
        # using sneaky save to avoid callback
        cloned_instance.update_columns(additional_data: cloned_instance.additional_data)
      end

      def store_result_in_s3
        @config_set ||= Account.current.config_sets.find_by(operation_context: InstanceManagement::ConfigSet.operation_contexts[:clone_account], target_account_id: sandbox_account_id)
        file_path = "#{@config_set.export_path}/api_name_compare.json"
        CloudAdapter::Storage.store(file_path, {api_name_compare: api_name_compare, corrupted_api_name: corrupted_api_name}.to_json, S3_CONFIG[:itil_bucket])
        file_path = "#{@config_set.export_path}/ins_cong_compare.json"
        CloudAdapter::Storage.store(file_path, {ins_config_compare: ins_config_compare, missing_ins_config: missing_ins_config}.to_json, S3_CONFIG[:itil_bucket])
      end

      def handle_exception(e)
        Rails.logger.info "[API_NAME_COMPARATOR]:: Execution failed with message: #{e.message} \n #{e.backtrace}"
        cloned_instance = Account.current.cloned_instances.find_by(cloned_account_id: sandbox_account_id, status: InstanceManagement::ClonedInstance.statuses[:completed])
        cloned_instance.additional_data ||= {}
        cloned_instance.additional_data[:data_comparator_status] = false
        cloned_instance.update_columns(additional_data: cloned_instance.additional_data)
      end

      def result_s3_link
        options = { expires_in: 7.days.to_i, :secure => true, 'response_content_type' => 'application/octet-stream'}

        @config_set ||= Account.current.config_sets.find_by(operation_context: InstanceManagement::ConfigSet.operation_contexts[:clone_account], target_account_id: sandbox_account_id)
        file_path = "#{@config_set.export_path}/api_name_compare.json"
        api_name_url = CloudAdapter::Storage.url_for(file_path, S3_CONFIG[:itil_bucket], options)
        file_path = "#{@config_set.export_path}/ins_cong_compare.json"
        ins_compare_url = CloudAdapter::Storage.url_for(file_path, S3_CONFIG[:itil_bucket], options)
        [api_name_url, ins_compare_url]
      end

      def remove_empty_hashes(result)
        result.each do |key, value|
          if value.is_a?(Hash)
            remove_empty_hashes(value)
            result.delete(key) if value.empty?
          end
        end
      end

      def send_result
        subject = "IM API_NAME Comparison [#{PodConfig['CURRENT_REGION']}] account_id: #{source_account_id} -  sandbox_account_id: #{sandbox_account_id}"
        Rails.logger.info "IM Api Name and instance configuration Comparison report:: #{format_api_name_result.inspect}"
        DevNotification.publish(SNS['im_data_comparison_topic'], subject, format_api_name_result)
      end

      def format_api_name_result
        s3_link = result_s3_link
        result = "API NAME COMPARE REPORT: #{s3_link[0]}\n\n"
        result += "INSTANCE  CONFIG COMPARRE REPORT:#{s3_link[1]}\n\n"
        result
      end

      def business_object_api_name(items)
        items.each do |item|
          lego_entity = item.lego_entity
          update_api_name_result(item)
          lego_entity.fields.each do |field|
            update_api_name_result(field)
          end
        end
      end

      def formserv_api_name(items, module_type)
        if module_type == 'CatalogItemConfiguration'
          items.each do |item|
            update_api_name_result(item)
            service_form_api_name(item)
          end
        else
          service_form_api_name(items)
        end
      end

      def service_form_api_name(item)
        item.flat_fields.each do |field|
          update_api_name_result(field)
          (field.choices || []).each do |choice|
            update_api_name_result(choice)
          end
        end
      end

      def status_api_name(module_type, items)
        if module_type == 'TicketFieldConfiguration'
          Workspace.current.ticket_status_values_from_cache.each do |status|
            update_api_name_result(status)
          end
        elsif module_type == 'ChangeFieldConfiguration'
          Workspace.current.change_status_values_from_cache.each do |status|
            update_api_name_result(status)
          end
        elsif module_type == 'ReleaseFieldConfiguration'
          Workspace.current.release_status_values_from_cache.each do |status|
            update_api_name_result(status)
          end
        elsif module_type == 'ProblemFieldConfiguration'
          Workspace.current.problem_status_values_from_cache.each do |status|
            update_api_name_result(status)
          end
        end
      end

      def source_api_name(module_type, items)
        return unless module_type == 'TicketFieldConfiguration'

        Workspace.current.ticket_sources_from_cache.each do |source|
          update_api_name_result(source)
        end
      end

      def field_choice_api_name(level1_choice)
        update_api_name_result(level1_choice)

        # level 2
        level1_choice.sub_picklist_values.find_each(batch_size: 100) do |level2_choice|
          update_api_name_result(level2_choice)
          # level 3
          level2_choice.sub_picklist_values.find_each(batch_size: 100) do |level3_choice|
            update_api_name_result(level3_choice)
          end
        end
      end

      def fields_api_name(items)
        items.each do |field|
          update_api_name_result(field)
          if field.category_field?
            Account.current.category_picklist_values.find_each(batch_size: 100) do |level1_choice|
              field_choice_api_name(level1_choice)
            end
          else
            # level 1
            field.picklist_values.find_each(batch_size: 100) do |level1_choice|
              field_choice_api_name(level1_choice)
            end
          end
        end
      end

      def compare_api_names(acc_a, aa_b)
        a_to_b = Hash.new { |h, k| h[k] = Hash.new(&h.default_proc) }
        api_name_compare[acc_a].each do |workspace, workspace_hash|
          workspace_hash.each do |module_type, module_hash|
            module_hash.each do |api_name, api_data|
              b_data = api_name_compare[aa_b][workspace][module_type][api_name]
              if api_data.blank? && b_data.blank?
                next
              elsif api_data.blank? && b_data.present?
                a_to_b[workspace][module_type][api_name] = [nil, b_data.dig(:label)]
              elsif api_data.present? && b_data.blank?
                a_to_b[workspace][module_type][api_name] = [api_data.dig(:label), nil]
              elsif api_data.dig(:label) != b_data&.dig(:label)
                a_to_b[workspace][module_type][api_name] = [api_data.dig(:label), b_data.dig(:label)]
              end
            end
          end
        end
        a_to_b
      end

      def compare_ins_config(acc_a, aa_b)
        a_to_b = Hash.new { |h, k| h[k] = Hash.new(&h.default_proc) }
        ins_config_compare[acc_a].each do |workspace, workspace_hash|
          workspace_hash.each do |module_type, module_hash|
            module_hash.each do |api_name, ins|
              b_ins = ins_config_compare[aa_b][workspace][module_type][api_name]
              if ins.blank? && b_ins.blank?
                next
              elsif ins.blank? && b_ins.present?
                a_to_b[workspace][module_type][api_name] = [nil, b_ins]
              elsif ins.present? && b_ins.blank?
                a_to_b[workspace][module_type][api_name] = [ins, nil]
              else
                ins = ins.slice('workspace_api_name', 'entity_api_name', 'entity_type', 'module_type', 'title', 'visible', 'parent_entity_api_name', 'parent_ws_api_name', 'parent_module_type', 'required')
                b_ins = b_ins.slice('workspace_api_name', 'entity_api_name', 'entity_type', 'module_type', 'title', 'visible', 'parent_entity_api_name', 'parent_ws_api_name', 'parent_module_type', 'required')
                ins_diff = Hashdiff.diff(ins, b_ins, use_lcs: false)
                next if ins_diff.blank?
                # Exclude keys with equal values from both hashes
                result_a = ins.reject { |key, value| b_ins[key] == value }
                result_b = b_ins.reject { |key, value| ins[key] == value }
                next if result_b.blank? && result_a.blank?
                a_to_b[workspace][module_type][api_name] = [result_a, result_b]
              end
            end
          end
        end
        a_to_b
      end

      def account_type
        Account.current.im_sandbox? ? :sandbox : :prod
      end

      def update_api_name_result(item, workspace = Workspace.current)
        log_api_name_taken(workspace, item)
        ins_config_compare[account_type][workspace.api_name][item.safe_send(:configuration_name)][item.safe_send(:entity_api_name)] = get_configuration(item) unless item.safe_send(:configuration_name) == 'Catalog::ItemFormFieldChoiceConfiguration'
        api_name_compare[account_type][workspace.api_name][item.safe_send(:configuration_name)][item.safe_send(:entity_api_name)] = { id: item.id, label: item.safe_send(:configuration_label) }
      end

      # ApiName Format validation is pending to be taken care
      def log_api_name_taken(workspace, item)
        return if api_name_compare[account_type][workspace.api_name][item.safe_send(:configuration_name)][item.safe_send(:entity_api_name)].blank?
        return if item.id == api_name_compare[account_type][workspace.api_name][item.safe_send(:configuration_name)][item.safe_send(:entity_api_name)][:id]
        corrupted_api_name[account_type][Workspace.current.api_name][item.safe_send(:configuration_name)][item.safe_send(:entity_api_name)][item.id][:api_name_taken] << { item.safe_send(:configuration_label) => api_name_compare[account_type][workspace.api_name][item.safe_send(:configuration_name)][item.safe_send(:entity_api_name)][:id] }
        corrupted_api_name[account_type][Workspace.current.api_name][item.safe_send(:configuration_name)][item.safe_send(:entity_api_name)][item.id][:api_name_taken].uniq!
        Rails.logger.info "[API_NAME_ALREADY_TAKEN]:: #{Workspace.current.attributes.slice('account_id', 'display_id', 'api_name').inspect} #{item.safe_send(:entity_api_name)} -> #{corrupted_api_name[account_type][Workspace.current.api_name][item.safe_send(:configuration_name)][item.safe_send(:entity_api_name)][item.id][:api_name_taken]}"
      end

      def log_config_taken(instance_config, instance_configs_by_id)
        return if instance_configs_by_id.blank? || instance_config&.entity_api_name.blank?
        instance_configs_by_id.each do |instance_config_by_id|
          next if instance_config_by_id.entity_api_name == instance_config.entity_api_name
          missing_ins_config[account_type][Workspace.current.api_name][instance_config.safe_send(:module_type)][instance_config.safe_send(:entity_api_name)][instance_config.safe_send(:entity_id)][:duplicate_configuration] << instance_config_by_id.attributes
          missing_ins_config[account_type][Workspace.current.api_name][instance_config.safe_send(:module_type)][instance_config.safe_send(:entity_api_name)][instance_config.safe_send(:entity_id)][:duplicate_configuration] .uniq!
          Rails.logger.info "[DUPLICATE_CONFIGURATION]:: #{Workspace.current.attributes.slice('account_id', 'display_id', 'api_name').inspect} #{instance_config.safe_send(:entity_api_name)} -> #{missing_ins_config[account_type][Workspace.current.api_name][instance_config.safe_send(:module_type)][instance_config.safe_send(:entity_api_name)][instance_config.safe_send(:entity_id)][:duplicate_configuration]}"
        end
      end

      def get_module_handler(module_type)
        InstanceManagement::Core::ModuleFactory.get_handler(module_type)
      end

      def is_remote_module?(module_type)
        InstanceManagement::InstanceModulesConfiguration.instance_configurations.dig(module_type, :remote)
      end

      def get_configuration(item)
        instance_config = item.safe_send(:configuration)
        instance_configs_by_id = InstanceManagement::InstanceConfiguration.where(module_type: item.safe_send(:configuration_name), workspace_api_name: item.safe_send(:ws_api_name), entity_type: item.class.name, entity_id: item.id)
        log_config_taken(instance_config, instance_configs_by_id)
        if item.safe_send(:entity_api_name).blank?
          Rails.logger.info "[BLANK_API_NAME]:: #{Workspace.current.attributes.slice('account_id', 'display_id', 'api_name').inspect} label:: #{item.safe_send(:configuration_label)}"
          corrupted_api_name[account_type][Workspace.current.api_name][item.safe_send(:configuration_name)][:blank_api_name] << item.safe_send(:configuration_label)
          corrupted_api_name[account_type][Workspace.current.api_name][item.safe_send(:configuration_name)][:blank_api_name].uniq!
          instance_config
        elsif instance_config.blank?
          missing_ins_config[account_type][Workspace.current.api_name][item.safe_send(:configuration_name)][:missing_configs] << item.safe_send(:entity_api_name)
          missing_ins_config[account_type][Workspace.current.api_name][item.safe_send(:configuration_name)][:missing_configs].uniq!
          Rails.logger.info "[MISSING_IM_CONFIGURATION]:: #{Workspace.current.attributes.slice('account_id', 'display_id', 'api_name').inspect} api_name:: #{item.safe_send(:entity_api_name)}"
          instance_config
        elsif instance_config.entity_api_name.blank? && item.safe_send(:entity_api_name).present?
          missing_ins_config[account_type][Workspace.current.api_name][instance_config.safe_send(:module_type)][item.safe_send(:entity_api_name)][instance_config.safe_send(:entity_id)][:duplicate_configuration] << instance_config.attributes
          missing_ins_config[account_type][Workspace.current.api_name][instance_config.safe_send(:module_type)][item.safe_send(:entity_api_name)][instance_config.safe_send(:entity_id)][:duplicate_configuration] .uniq!
          Rails.logger.info "[DUPLICATE_CONFIGURATION]:: #{Workspace.current.attributes.slice('account_id', 'display_id', 'api_name').inspect} #{instance_config.safe_send(:entity_api_name)} -> #{missing_ins_config[account_type][Workspace.current.api_name][instance_config.safe_send(:module_type)][item.safe_send(:entity_api_name)][instance_config.safe_send(:entity_id)][:duplicate_configuration]}"
        else
          child_configuration = true if instance_config.module_type == 'ItilSharedPicklistConfiguration'
          child_configuration ||= InstanceManagement::InstanceModulesConfiguration.instance_configurations[instance_config.module_type][:visible]
          validate_child_configuration(instance_config) if child_configuration.present?
          instance_config.attributes
        end
      end

      def validate_child_configuration(instance_config)
        parent_attributes = instance_config.slice( 'parent_entity_api_name', 'parent_ws_api_name', 'parent_module_type')
        return unless parent_attributes.any? { |key, value| value.blank? }
        Rails.logger.info "[INVALID_CHILD_CONFIG]:: #{Workspace.current.attributes.slice('account_id', 'display_id', 'api_name').inspect} #{instance_config.inspect}"
        missing_ins_config[account_type][Workspace.current.api_name][item.safe_send(:configuration_name)][:invalid_child_config] << instance_config
        missing_ins_config[account_type][Workspace.current.api_name][item.safe_send(:configuration_name)][:invalid_child_config].uniq!
      end
    end
  end
end

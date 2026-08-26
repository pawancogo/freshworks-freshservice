# frozen_string_literal: true

module InstanceManagement
  module Core
    require 'hashdiff'
    class DataImporter
      include InstanceManagement::Constants
      include InstanceManagement::Core::Helpers::StorageHelper
      include InstanceManagement::InstanceConfigurationHelper

      attr_reader :source_account_id, :target_account_id, :config_set_path, :export_config_set_id, :config_set, :query_params,
        :source_instance, :target_instance, :config_set_name, :config_set_description, :operation_context, :workspace_id, :target_workspace_id, :execute_non_completed

      ATTEMPT = {
        1 => 1,
        2 => 2,
        3 => 3
      }

      MAX_RETRY = 3

      def initialize(params)
        @source_account_id = params[:source_account_id]
        @target_account_id = Account.current.id
        @source_instance = InstanceManagement::ClonedInstance.find_by(cloned_account_id: source_account_id)
        @target_instance = InstanceManagement::ClonedInstance.find_by(cloned_account_id: target_account_id)
        @config_set_name = params[:config_set_name]
        @config_set_description = params[:config_set_description]
        @config_set_path = params[:config_set_path]
        @export_config_set_id = params[:export_config_set_id]
        @target_workspace_id = params[:target_workspace_id]
        @workspace = Account.current.workspaces_from_cache.detect { |workspace| workspace.api_name == params[:workspace_api_name] } || Account.current.global_workspace_from_cache
        @operation_context = params[:operation_context] || InstanceManagement::ConfigSet.operation_contexts[:clone_account]
        @config_set = params[:config_set] || import_config_set_from_index
        @retry_attempts_for_partial_saved = 0
        @query_params  = {}
        Rails.logger.info("Data Importer special log:: #{Account.current.er_sandbox_sdk?}")
        download_bulk_dump_and_extract(config_set)
        # download_dump_and_extract(config_set)
      end

      def perform_with_retry(max_attempts: ATTEMPT[2], sleep_interval: 1)
        raised_exception = nil
        retry_block(max_attempts) do |current_attempt|
          perform(current_attempt)
        end
        process_paritially_completed_items
        update_config_set_status
        target_instance.account_created! if config_set.clone_account?
      rescue Sidekiq::Shutdown => e
        ::Utils::TaggedLogger.info("message = Sidekiq shutdown occurred, config_set_id: #{config_set.id}", 'SidekiqShutdown')
        raised_exception = e.class.name
      ensure
        return if raised_exception == 'Sidekiq::Shutdown'
        cleanup_dump_files(config_set)
        cleanup_all_configuration_cache
      end

      private

      def retry_block(max_attempts, sleep_interval: 1, &block)
        attempts = 0
        begin
          attempts += 1
          yield(attempts)
          raise InstanceManagement::Exceptions::CustomRetryException if retry_needed? # Need to write custom Excepton for dependencies
        rescue InstanceManagement::Exceptions::CustomRetryException => ex
          Rails.logger.error("SYSTEM_OR_VALIDATION_FAILURE:: RETRY_COUNT- #{attempts}, RETRY_WORKSPACE - #{Workspace.current.api_name}, Failed to import the config set #{config_set.id} - #{ex.message} - #{ex.backtrace.join('\n')}")
          retry if attempts < max_attempts
        rescue => ex
          # attemps count will be 3 for global and 2 for local, will modify message properly once tested
          Rails.logger.error("UNCAUGHT_FAILURE:: RETRY_COUNT- #{attempts + 1}, RETRY_FAILED_FOR_WORKSPACE - #{Workspace.current.api_name}, Failed to import the config set #{config_set.id} - #{ex.message} - #{ex.backtrace.join('\n')}}")
          retry if attempts < max_attempts
        end
      end

      def perform(current_attempt)
        Time.use_zone(ApiConstants::UTC) do
          retry_global_attempts = (current_attempt < ATTEMPT[2]) ? ATTEMPT[2] : ATTEMPT[1]
          retry_block(retry_global_attempts) do
            Rails.logger.info("IMPORTING GLOBAL")
            import_global_configurations
          end
          import_local_configurations
        end
      end

      def import_global_configurations
        workspace = Account.current.global_workspace_from_cache.make_current

        available_modules = execute_non_completed ? not_completed_modules_for_import(config_set, workspace) : modules_for_import(config_set, workspace)

        begin
          Ams::WorkspaceService.new.create_workspace({ workspace_id: workspace.display_id })
          Rails.logger.info("[AMS-SANDBOX-INFO] Global workspace service creation completed")
        rescue => e
          Rails.logger.info "[AMS-SANDBOX-ERROR] Failed in creating global ams workspace: #{e} :: #{e.backtrace}"
        end

        filtered_global_module_order.each do |module_type, module_config_data|
          next unless available_modules.include?(module_type)
          workspace.make_current
          remote_module = !!module_config_data[:remote]
          import_module(workspace, module_type, remote_module)
        end
      end

      def import_local_configurations
        Account.current.workspaces.each do |workspace|
          next if workspace.global_workspace?
          available_modules = execute_non_completed ? not_completed_modules_for_import(config_set, workspace) : modules_for_import(config_set, workspace)
          workspace.make_current

          if workspace.non_global_it_like_template?
            Rails.logger.info("[AMS-SANDBOX-INFO] Workspace service creation initiated")
            begin
              Ams::WorkspaceService.new.create_workspace({ workspace_id: workspace.display_id })
              Rails.logger.info("[AMS-SANDBOX-INFO] Workspace service creation completed")
            rescue => e
              Rails.logger.info "[AMS-SANDBOX-ERROR] Failed in invoking create workspace: #{e} :: #{e.backtrace}"
            end
          end
          filtered_local_module_order.each do |module_type, module_config_data|
            next unless available_modules.include?(module_type)
            remote_module = !!module_config_data[:remote]
            import_module(workspace, module_type, remote_module)
          end
          Workspace.current.im_post_import({ seed_fixtures: operation_context == InstanceManagement::ConfigSet.operation_contexts[:clone_account] })
        end
      end

      def import_module(workspace, module_type, remote_module)
        max_pass = max_number_of_passes(module_type)
        if intra_module_dependency_configuration?(module_type)
          intra_pass = 1
          loop do
            items_count = import_module_configurations(workspace, module_type, remote_module)
            break if intra_pass > max_pass || items_count.zero?
            intra_pass += 1
          end
        else
          import_module_configurations(workspace, module_type, remote_module)
        end
      end

      def import_module_configurations(workspace, module_type, remote_module)
        module_start = Time.zone.now
        @module_count = 0
        puts $/ + "Importing #{module_type} for workspace #{workspace.api_name}" + $/
        Rails.logger.info("========== DATA_IMPORTER Importing #{module_type} #{remote_module} for workspace #{workspace.api_name} starts ==========")
        handler_object = InstanceManagement::Core::ModuleFactory.get_handler(module_type)
        executable_config_items = fetch_executable_config_items(workspace, module_type)
        process_config_items(executable_config_items, handler_object, workspace, module_type, remote_module)

        begin
          handler_object.post_import_changes
        rescue => e
          ::Utils::TaggedLogger.info("Error in Post Import Execution | configuration_class = #{module_type.inspect} | message = #{e.message.inspect}", nrel: 1)
          ::Utils::TaggedLogger.info("Error in Post Import Execution | backtrace = #{e.backtrace.inspect}")
        end
        Rails.logger.info "========== DATA_IMPORTER Import #{@module_count} #{module_type} for workspace #{workspace.api_name} ends and took #{(Time.zone.now - module_start).to_f} ms - Avg time - #{(Time.zone.now - module_start).to_f / @module_count} ms ========="
        @module_count
      end

      def fetch_executable_config_items(workspace, module_type)
        query = query_params.merge({ module_type: module_type, workspace_api_name: workspace.api_name })
        config_set.config_set_items.where(query).non_completed.order(id: :asc)
      end

      def process_config_items(config_set_items, handler_object, workspace, module_type, remote_module)
        config_set_items.find_in_batches(batch_size: 300) do |config_set_items_batch|
          Rails.logger.info("-------- DATA_IMPORTER for #{module_type} #{remote_module} for workspace #{workspace.api_name} starts - #{config_set_items_batch.pluck(:entity_api_name).inspect} -------")
          workspace.init_configuration_cache
          if remote_module
            process_remote_config_items(config_set_items_batch, handler_object, workspace, module_type)
          else
            process_local_config_items(config_set_items_batch, handler_object, workspace, module_type)
          end
        end
      end

      def process_local_config_items(config_set_items_batch, handler_object, workspace, module_type)
        record_by_api_name = handler_object.find_configs_by_api_names(config_set_items_batch.map(&:entity_api_name))
        Rails.logger.info("DATA_IMPORTER:: record_by_api_name:: #{record_by_api_name.inspect}")
        config_set_items_batch.each do |config_set_item|
          Rails.logger.info("************ DATA_IMPORTER importing start config_set_item:: #{config_set_item.inspect} *********")
          process_single_local_item(config_set_item, record_by_api_name, workspace, module_type)
        end
        Rails.logger.info("-------- DATA_IMPORTER for #{module_type} for workspace #{workspace.api_name} ends - #{config_set_items_batch.pluck(:entity_api_name).inspect} -------")
      end

      def process_single_local_item(config_set_item, record_by_api_name, workspace, module_type)
        start_time = Time.zone.now
        @module_count += 1
        begin
          model_hash = fetch_model_hash(config_set_item)
          module_handler = InstanceManagement::Core::ModuleFactory.get_handler(module_type)
          module_handler.operation_context = operation_context
          module_handler.source_account_id = source_account_id
          module_handler.source_workspace = @workspace
          status, model_id, model, unresolved_dependencies = module_handler.import(record_by_api_name[config_set_item.entity_api_name], config_set_item.entity_api_name, model_hash, import_options(config_set_item))
          save_process_status(config_set_item, status || :system_failed, start_time, validation_message: :sync_success, unresolved_dependencies: unresolved_dependencies)
          module_handler.sync_configuration_cache(config_set_item.entity_api_name, model_id, model)
          module_handler.post_item_import
          print '.'
          Rails.logger.info("************ DATA_IMPORTER importing completed config_set_item:: #{config_set_item.inspect} *********")
        rescue InstanceManagement::Exceptions::CustomRetryException => ex
          error_msg = "Import config set item partially completed - #{ex.message} with #{ex.backtrace.join('\n')}"
          save_process_status(config_set_item, :partially_completed, start_time, validation_message: :partially_completed, error_msg: error_msg)
          send_error_notification(config_set_item, error_msg)
        rescue InstanceManagement::Exceptions::DraftException => ex
          error_msg = "Import config set item sync success in draft state - #{ex.message} with #{ex.backtrace.join('\n')}"
          save_process_status(config_set_item, :completed, start_time, validation_message: :saved_as_draft, error_msg: error_msg)
          send_error_notification(config_set_item, error_msg)
        rescue InstanceManagement::Exceptions::MissingDependencyException => ex
          error_msg = "Import config set item failed dependency was not resolved - #{ex.message} with #{ex.backtrace.join('\n')}"
          save_process_status(config_set_item, :system_failed, start_time, validation_message: :partially_completed, error_msg: error_msg)
          send_error_notification(config_set_item, error_msg)
        rescue InstanceManagement::Exceptions::ImportValidationException, ActiveRecord::RecordInvalid => ex
          error_msg = "Import config set item partially completed - #{ex.message} with #{ex.backtrace.join('\n')}"
          save_process_status(config_set_item, :validation_failed, start_time, validation_message: "#{ex.message.humanize}", error_msg: error_msg)
          send_error_notification(config_set_item, error_msg)
        rescue ActiveRecord::RecordNotUnique, InstanceManagement::Exceptions::NameTakenException => ex
          error_msg = "Import config set item failed - #{ex.message} with #{ex.backtrace.join('\n')}"
          save_process_status(config_set_item, :validation_failed, start_time, validation_message: I18n.t("activerecord.errors.models.instance_management/config_set.name_taken_error"), error_msg: error_msg)
          send_error_notification(config_set_item, error_msg)
        rescue InstanceManagement::Exceptions::NestedLevelConflictException => ex
          error_msg = "Import config set item partially completed - #{ex.message} with #{ex.backtrace.join('\n')}"
          save_process_status(config_set_item, :partially_completed, start_time, validation_message: "#{ex.message.humanize}", error_msg: error_msg)
          send_error_notification(config_set_item, error_msg)
        rescue => ex
          error_msg = "Import config set item failed - #{ex.message} with #{ex.backtrace.join('\n')}"
          save_process_status(config_set_item, :system_failed, start_time, validation_message: :system_failed, error_msg: error_msg)
          send_error_notification(config_set_item, error_msg)
        end
      end

      def fetch_import_data_arr(config_set_items_slice)
        config_set_items_slice.map do |config_set_item|
          JSON.parse(fetch_config_set_module_hash_local(config_set_item, true), symbolize_names: true)
        end
      end

      def fetch_model_hash(config_set_item)
        JSON.parse(fetch_config_set_module_hash_local(config_set_item), symbolize_names: true)
      end

      def import_options(config_set_item)
        { account_clone: true, operation_context: operation_context, first_pass: config_set_item.not_processed?, pass: config_set_item.pass }
      end

      def process_remote_config_items(config_set_items_batch, handler_object, workspace, module_type)
        handler_object.operation_context = operation_context
        handler_object.source_account_id = source_account_id
        handler_object.source_workspace = @workspace
        handler_object.last_retry = !!@execute_non_completed
        config_set_items_batch.each_slice(REMOTE_MODULE_BATCH_SIZE) do |config_set_items_slice|
          start_time = Time.zone.now
          begin
            import_data_arr = fetch_import_data_arr(config_set_items_slice)
            import_object = handler_object.import_batch(config_set_items_slice, import_data_arr)
            process_response(start_time, import_object, config_set_items_slice)
          rescue StandardError => e
            error_msg = "Remote import batch failed for #{module_type} in workspace #{workspace.api_name}: #{e.message}"
            Rails.logger.error("#{error_msg}\n#{e.backtrace.join("\n")}")

            # Mark all items in this slice as failed
            config_set_items_slice.each do |config_set_item|
              @module_count += 1
              save_process_status(
                config_set_item,
                :system_failed,
                start_time,
                validation_message: :system_failed,
                error_msg: error_msg
              )
              send_error_notification(config_set_item, error_msg)
            end
          end
        end
      end

      def process_response(start_time, import_object, config_set_items)
        config_set_items.each do |config_set_item|
          @module_count += 1
          import_response_object = import_object[:import_response][config_set_item.entity_api_name]
          import_status = import_response_object[:status]
          unresolved_dependencies = import_object[:unresolved_dependencies][config_set_item.id]
          validation_message =
            if import_status.eql?(InstanceManagement::ConfigSetItem.statuses[:completed])
              :sync_success
            else
              import_response_object[:validation_message] || InstanceManagement::ConfigSetItem.statuses.invert[import_status]
            end
          save_process_status(config_set_item, import_status, start_time, {
                                                                            validation_message: validation_message,
                                                                            unresolved_dependencies: unresolved_dependencies,
                                                                            error_msg: import_response_object[:error_messsage]
                                                                          })
        end
      end

      def save_process_status(config_set_item, status, start_time, options = {})
        if Account.current.im_remove_unresolved_dependencies?
          Rails.logger.info("Removing unresolved dependencies for #{config_set_item.module_type} #{config_set_item.entity_api_name} unresolved_dependencies: #{options[:unresolved_dependencies].inspect}")
          options.delete(:unresolved_dependencies)
        end
        current_duration = (Time.zone.now - start_time).to_f * 1000 # duration in ms
        config_set_item.update(
          status: status,
          validation_message: options[:validation_message],
          duration: config_set_item.duration + current_duration,
          pass: config_set_item.pass + 1,
          unresolved_dependencies: options[:unresolved_dependencies],
          import_exceptions: options[:error_msg]
        )
      end

      def import_config_set_from_index
        config_set = InstanceManagement::ConfigSet.find_or_initialize_by(linked_config_set_id: export_config_set_id)
        if config_set.new_record?
          config_set.assign_attributes(
            name: config_set_name,
            description: config_set_description,
            operation_type: :import_set,
            operation_context: operation_context,
            workspace_id: @workspace.display_id,
            source_instance_id: source_instance.id,
            target_instance_id: target_instance.id,
            source_account_id: source_account_id,
            target_account_id: target_account_id,
            target_workspace_id: target_workspace_id
          )
          config_set.save!
        end
        return config_set if config_set.initiated?

        find_each_items_from_index_csv("#{config_set_path}/index.csv") do |item_hash_batch|
          config_set_items = []
          item_hash_batch.each do |item_hash|
            config_set_items << InstanceManagement::ConfigSetItem.new(
              config_set_id: config_set.id,
              workspace_api_name: item_hash[:workspace_api_name],
              module_type: item_hash[:module_type],
              entity_api_name: item_hash[:entity_api_name],
              title: item_hash[:title],
              entity_type: item_hash[:entity_type],
              status: InstanceManagement::ConfigSetItem.statuses[:not_processed]
            )
          end
          config_set.bulk_save_items(config_set_items)
        end

        config_set.initiated!
        config_set
      end

      def modules_for_import(config_set, workspace)
        config_set.config_set_items.where(workspace_api_name: workspace.api_name).executable.distinct.pluck(:module_type)
      end

      def not_completed_modules_for_import(config_set, workspace)
        config_set.config_set_items.where(workspace_api_name: workspace.api_name).non_completed.distinct.pluck(:module_type)
      end

      def process_paritially_completed_items
        Rails.logger.info("PARTIALLY_COMPLETED_ITEMS_LAST_RETRY_ATTEMPTS for config_set: #{config_set.id}")
        partially_saved_item_count = config_set.config_set_items.where(status: InstanceManagement::ConfigSetItem.statuses[:partially_completed]).count
        return false unless partially_saved_item_count.positive?
        @execute_non_completed = true
        begin
          perform(MAX_RETRY + 1)
        rescue => ex
          Rails.logger.error("UNCAUGHT_FAILURE:: RETRY_COUNT- #{MAX_RETRY + 1}, RETRY_FAILED_FOR_WORKSPACE - #{Workspace.current.api_name}, Failed to import the config set #{config_set.id} - #{ex.message} - #{ex.backtrace.join('\n')}}")
        end
      end

      def update_config_set_status
        item_count = config_set.config_set_items.group(:status).count
        completed_item_count = item_count['completed'].to_i
        failed_item_count = item_count.reject { |key, _| key.eql?('completed') || key.nil? }.values.sum
        partially_completed_items = item_count['partially_completed'].to_i
        status = InstanceManagement::ConfigSet.statuses[:completed]
        if partially_completed_items.positive? || (failed_item_count.positive? && completed_item_count.positive?)
          status = InstanceManagement::ConfigSet.statuses[:partially_failed]
        elsif failed_item_count.positive?
          status = InstanceManagement::ConfigSet.statuses[:failed]
        end
        config_set.update(status: status)
        Rails.logger.info("Successfully imported the config set #{config_set.id}") if config_set.completed?
      end

      def send_error_notification(config_set_item, error_msg)
        Rails.logger.error("[ConfigSetItem]: #{config_set_item.inspect}, [Error]: #{error_msg.inspect}")
        # Commenting this temporarily till create errors are stable with respect to api_name and configuration
        # return if config_set_item.pass <= 1

        # domain = Account.current.full_domain
        # process = operation_context.eql?(InstanceManagement::ConfigSet.operation_contexts[:clone_account]) ? 'Account Clone' : 'Sync'
        # subject = "Sandbox[2.0][#{process}]: Production account #{Account.current.id}"
        # message = "Sandbox[2.0]: #{domain} \n #{config_set_item.inspect}\n\n[Error]: #{error_msg}"
        # DevNotification.publish(SNS['workspace_account_migration'], subject, message)
      end

      def retry_needed?
        config_set.config_set_items.executable.exists?
      end

      def intra_module_dependency_configuration?(module_type)
        InstanceManagement::InstanceModulesConfiguration.instance_configurations[module_type.to_s][:intra_dependent].present?
      end

      def max_number_of_passes(module_type)
        InstanceManagement::InstanceModulesConfiguration.instance_configurations[module_type.to_s][:multipass_max] || 2
      end

      def log_diff(entity_api_name, module_handler, model_hash, model)
        target_hash = JSON.parse(module_handler.export(model).to_json, symbolize_names: true)
        result = Hashdiff.diff(model_hash, target_hash)
        return if result.blank?

        Rails.logger.error("source ==> #{model_hash}")
        Rails.logger.error("target ==> #{target_hash}")
        Rails.logger.error("result ==> #{entity_api_name} ==> #{result}")
        # raise 'Diff difference'
      end

      def cleanup_all_configuration_cache
        Account.current.workspaces_from_cache.each do |workspace|
          workspace.cleanup_configuration_cache
          workspace.cleanup_skip_resolve_list(source_account_id)
        end
      end
    end
  end
end

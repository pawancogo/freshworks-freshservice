# frozen_string_literal: true
class MicroserviceFlowService
  class << self
    include InstanceManagement::Core::Helpers::StorageHelper
    include InstanceManagement::InternalInstanceConfig::Constants
    include InstanceManagementClient::RedisUtil
    # ------------------------------------------------------------------------
    # 1) Add or update microservice statuses (initiated once per config_set).
    #
    # @param [InstanceManagement::ConfigSet] config_set
    # @param [Array<Service>] remote_services (each service has .id, .name, etc.)
    # @param [Integer] cloned_instance_id
    # ------------------------------------------------------------------------

    def update_services_meta(config_set)
      Rails.logger.info "[RemoteClone] Starting remote clone initiation for config_set: #{config_set.id}"
      services = all_services
      add_or_update_microservice_statuses(config_set, services)
    end

    def add_or_update_microservice_statuses(config_set, services)
      Rails.logger.info("[MicroserviceFlowService] Initializing status tracking for #{services.length} services")

      config_set.with_lock do
        data = config_set.additional_data || {}
        data['microservices_meta'] ||= {}

        services.each do |service|
          existing = data['microservices_meta'][service.id.to_s]
          unless existing
            data['microservices_meta'][service.id.to_s] = {
              'service_name' => service.name,
              'status'       => STATUS[:OPEN],
              'last_error'   => nil,
              'initiated_at' => Time.zone.now.utc.iso8601
            }
          end
        end

        config_set.additional_data = data
        config_set.save!
      end
    end

    # Update the status/error for a microservice inside a ConfigSet
    # and persist to DB (in additional_data JSON).
    #
    # Uses a lock to avoid overwriting JSON changes from other threads.
    # args = { config_set_id: config_set_id, service_id: service_id, new_status: status, error_message: error_message }
    def update_microservice_status(args)
      return if skip_update_microservice_status(args[:new_status])

      config_set = args[:config_set]
      service_id = args[:service_id]
      new_status = args[:new_status]
      error_message = args[:error_message]

      Rails.logger.info "[RemoteClone] Updating status for service #{service_id} to: #{new_status}"
      config_set.microservice_status_update = new_status
      config_set.with_lock do
        additional_data = config_set.additional_data || {}
        microservices_meta = additional_data['microservices_meta'] || {}
        entry = microservices_meta[service_id.to_s]
        unless entry
          # If there's no entry, we could create one or now logging a warning.
          Rails.logger.info("[MicroserviceFlowService] No microservice entry found for service_id=#{service_id} in ConfigSet ID=#{config_set.id}")
          return
        end
        entry['status']     = new_status
        entry['last_error'] = error_message if error_message
        entry['updated_at'] = Time.current.iso8601
        additional_data['microservices_meta'] = microservices_meta
        config_set.update!(additional_data: additional_data)
      end
    end

    def update_all_microservice_status(args)
      return if skip_update_microservice_status(args[:new_status])
      config_set = args[:config_set]
      new_status = args[:new_status]

      Rails.logger.info "[MicroserviceFlowService]: Updating status #{new_status} for all service"
      config_set.microservice_status_update = new_status
      config_set.with_lock do
        additional_data = config_set.additional_data || {}
        microservices_meta = additional_data['microservices_meta'] || {}
        microservices_meta.each_key do |service_id|
          entry = microservices_meta[service_id.to_s]
          entry['status']     = new_status
          entry['updated_at'] = Time.current.iso8601
        end
        additional_data['microservices_meta'] = microservices_meta
        config_set.update!(additional_data: additional_data)
      end
    end

    def skip_update_microservice_status(status)
      return true unless Account.current.er_sandbox_sdk?
      return false if status.present?

      Rails.logger.error '[MicroserviceFlowService]: New status is not passed'
      true
    end

    def trigger_import(config_set)
      Rails.logger.info("[MicroserviceFlowService]: All microservices finished for ConfigSet ID=#{config_set.id}, proceeding with final steps.")

      begin
        store_config_set_index(config_set)
        update_export_config_set_status(config_set)

        if config_set.target_cloned_instance.additional_data&.dig('cross_pod')
          cleanup_stale_cloned_instance(config_set)
          trigger_cross_pod_sign_up(config_set)
        else
          enqueue_data_import_worker(config_set)
        end
      rescue => e
        Rails.logger.error("[MicroserviceFlowService]: Error during final steps: #{e.message}")
        Rails.logger.error(e.backtrace&.join("\n"))
        raise(e)
      end
    end

    def all_services_met_status?(config_set, status)
      microservices_meta = config_set.additional_data['microservices_meta'] || {}
      statuses = [status, STATUS[:FAILED]]
      status_met = microservices_meta.all? { |_service_id, meta| statuses.include?(meta['status']) }
      Rails.logger.info("[MicroserviceFlowService] Not all microservices are done for ConfigSet ID=#{config_set.id}, for status #{status}") unless status_met
      status_met
    end

    # Identify remote microservices that should be cloned.
    # This can be refined to only those that are verified, or that have
    # instance_service_modules with remote_module == true, etc.
    def find_remote_services
      # Example: only verified services that have at least one remote_module with modules active
      InstanceService.joins(:instance_service_modules).where(verified: true, is_remote:true, instance_service_modules: { status: InstanceServiceModuleMapping.statuses[:active] }).distinct
    end

    def all_services
      # Example: only verified services that have at least with modules active
      InstanceService.joins(:instance_service_modules).where(verified: true, instance_service_modules: { status: InstanceServiceModuleMapping.statuses[:active] }).distinct
    end

    def initiate_remote_clone(service, config_set, clone_type)
      Rails.logger.info "[RemoteClone] Preparing clone initiation for service: #{service.name} of type #{clone_type}"

      module_data = InstanceServiceModuleMapping.active_remote_modules
                                                 .where(instance_service_id: service.id)
                                                 .pluck(:module_name, :module_config_name)

      module_names = module_data.map(&:first).uniq
      module_mappings = build_module_mappings(module_data)

      update_redis_last_activity_time( Account.current.id, config_set.id, service.id, clone_type)

      params = remote_clone_params(config_set, module_names, clone_type, module_mappings)
      make_api_request(service, clone_type, params)

      status = fetch_status_by_clone_type(clone_type)
      MicroserviceFlowService.update_microservice_status({ config_set: config_set, service_id: service.id, new_status: status })
      Rails.logger.info "[RemoteClone] Clone Initiation successful for service: #{service.name} of type #{clone_type}"
    end

    def make_api_request(service, clone_type, params)
      init_clone_response = service.send("init_clone_#{clone_type}", params)
      Rails.logger.info "[RemoteClone] Service #{service.name} responded with code: #{init_clone_response[:code]}"

      return if init_clone_response[:code] == 200 || init_clone_response[:code] == 202

      error = "Remote clone initiation failed. Code: #{init_clone_response[:code]}, Error: #{init_clone_response[:error]}"
      Rails.logger.error "[RemoteClone] #{error}"
      raise error
    end

    def remote_clone_params(config_set, module_names, clone_type, module_mappings = {})
      {
        account_id: config_set.source_account_id,
        user_id: config_set.created_by,
        config_set_id: config_set.id,
        cloned_instance_id: config_set.target_instance_id,
        workspace_id: config_set.workspace_id,
        models: module_names,
        module_config_mappings: Hash(module_mappings),
        account_state: Account.current.subscription_from_cache.state,
        clone_type: clone_type
      }
    end

    def initiate_remote_clones(config_set, clone_type)
      remote_services = find_remote_services
      Rails.logger.info "[RemoteClone] Starting Remote Clones.{ config_set: #{config_set.id}, clone_type: #{clone_type}, service_count: #{remote_services.length} }"
      successful_initiations = 0
      remote_services.each do |service|
        begin
          initiate_remote_clone(service, config_set, clone_type)
          successful_initiations += 1
        rescue => e
          Rails.logger.error "[RemoteClone] Failed to initiate remote export for service #{service.name} of clone_type: #{clone_type}: #{e.message}"
          MicroserviceFlowService.update_microservice_status({ config_set: config_set, service_id: service.id, new_status: STATUS[:FAILED] , error_message: e.message })
        end
      end
      successful_initiations.positive?
    end

    # Decide if the overall config_set is completed, partially_failed, or failed
    def update_export_config_set_status(config_set)
      Rails.logger.info("[MicroserviceFlowService] update_export_config_set_status for ConfigSet ID=#{config_set.id}")
      item_status_count      = config_set.config_set_items.group(:status).count
      completed_item_count   = item_status_count['completed'].to_i
      failed_item_count      = item_status_count.reject { |status, _| status.eql?('completed') }.values.sum

      new_status = InstanceManagement::ConfigSet.statuses[:completed]
      if failed_item_count.positive?
        new_status = completed_item_count.positive? ? InstanceManagement::ConfigSet.statuses[:partially_failed] : InstanceManagement::ConfigSet.statuses[:failed]
      end

      config_set.update!(status: new_status)
    end

    private

    def fetch_status_by_clone_type(clone_type)
      case clone_type
      when CLONE_TYPES[:CONFIGURATION_META]
        STATUS[:CONFIGURATION_SYNC_STARTED]
      when CLONE_TYPES[:CONFIGURATION_DATA]
        STATUS[:DATA_EXPORT_STARTED]
      end
    end

    def find_config_set(config_set_id)
      config_set = InstanceManagement::ConfigSet.find_by(id: config_set_id)
      raise("ConfigSet not found for ID=#{config_set_id}") if config_set.blank?
      config_set
    end

    def trigger_cross_pod_sign_up(config_set)
      move_files_to_global_pod(config_set)
      request_params = cross_pod_signup_params(config_set)
      destination_pod = request_params.delete('target_region')
      sign_up_data = InstanceManagement::InstanceCreator.new.build_signup_data(Account.current, User.current, config_set.target_cloned_instance)
      request_params.merge!(sign_up_data)
      request_params[:export_config_set_id] = config_set.id
      request_params.deep_symbolize_keys!
      Rails.logger.info 'Trigger Cross Pod API'
      Rails.logger.info request_params.inspect
      Fdadmin::ApiCalls.connect_regional_pod(request_params, destination_pod, :post, PodConfig['pod_paths']['pod_endpoint'])
    end

    # Destroys the source ClonedInstance after cross-pod export completes on the SOURCE pod.
    def cleanup_stale_cloned_instance(config_set)
      cloned_instance = config_set.target_cloned_instance
      return if cloned_instance.blank?
      Rails.logger.info("[MicroserviceFlowService][SourcePod]: Source Account ID=#{Account.current.id}, ClonedInstance ID=#{cloned_instance.id}")
      cloned_instance.destroy!
    rescue => e
      Rails.logger.error("[MicroserviceFlowService][SourcePod]: Failed to destroy source ClonedInstance ID=#{cloned_instance&.id}: #{e.message}")
      Rails.logger.error(e.backtrace&.join("\n"))
      # this is cleanup and shouldn't block the cross-pod clone
    end

    # Builds module_config_mappings for modules that share the same model but have different config types.
    # Example: BusinessRule => [ProblemBusinessRuleConfiguration, TicketTaskBusinessRuleConfiguration, ProblemTaskBusinessRuleConfiguration]
    def build_module_mappings(module_data)
      module_data
        .select { |module_name, _| MODULES_REQUIRING_CONFIG_MAPPINGS.include?(module_name) }
        .group_by(&:first)
        .transform_values { |values| values.map(&:last) }
    end

    def cross_pod_signup_params(config_set)
      params_json = $redis_others.get(Itil::RedisKeys::IM_CROSS_POD_SIGN_UP_PARAMS % { account_id: Account.current.id, cloned_instance_id: config_set.target_instance_id })
      return if params_json.blank?
      JSON.parse(params_json)
    end

    def enqueue_data_import_worker(config_set)
      # Original logic for enqueuing data import worker
      Rails.logger.info("[MicroserviceFlowService] enqueue_data_import_worker for ConfigSet ID=#{config_set.id}")

      SidekiqWorker.enqueue(
        InstanceManagement::DataImportWorker,
        account_id:             config_set.target_account_id,
        source_account_id:      config_set.source_account_id,
        target_account_id:      config_set.target_account_id,
        cloned_instance_id:     config_set.target_instance_id,
        current_user_email:     User.current&.email,
        export_config_set_id:   config_set.id,
        config_set_path:        config_set.export_path,
        config_set_name:        config_set.name,
        config_set_description: config_set.description,
        workspace_api_name:     config_set.workspace.api_name,
        final_pass:             true
      )
    end
  end
end

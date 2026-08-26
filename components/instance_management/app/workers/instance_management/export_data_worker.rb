# frozen_string_literal: true
module InstanceManagement
  class ExportDataWorker < BaseWorker
    sidekiq_options queue: :im_clone_data, retry: 3

    include InstanceManagement::InternalInstanceConfig::Constants
    include InstanceManagement::Core::Helpers::BoReferredEntity
    include InstanceManagement::Core::Helpers::ConfigSetHelper

    def perform(args)
      begin
        args.deep_symbolize_keys!
        Sharding.select_shard_of(args[:account_id]) do
          set_source_context(args)
          InstanceManagement::DependencyCalculatorWorker.new.perform({
            account_id: args[:account_id],
            acts_as_tenant: true,
            action: :populate
          })

          create_csi_for_remote_dependency
          Rails.logger.info("[MicroserviceFlowService] Invoke Microservice for data ConfigSet ID=#{@config_set.id}")
          MicroserviceFlowService.initiate_remote_clones(@config_set, CLONE_TYPES[:CONFIGURATION_DATA])

          trigger_monolithic_export(@config_set)
        end
      rescue => e
        error_msg = "#{e.message} backtrace:: #{e.backtrace.join("\n")}"
        @config_set.target_cloned_instance.update(status: InstanceManagement::ClonedInstance.statuses[:creation_error], last_error_msg: error_msg)
        Rails.logger.info "Creation of instance failed with exception #{e.message} backtrace #{e.backtrace.join("\n")}"
      end
    end

    private

    def trigger_monolithic_export(config_set)
      monolithic_service_id = InstanceService.itil_desk_service.pick(:id)

      Rails.logger.info("[MicroserviceFlowService] Invoke itildesk for data ConfigSet ID=#{config_set.id}")

      unless config_set.configuration_set?
        update_service_status(config_set, monolithic_service_id, STATUS[:DATA_EXPORT_STARTED])
        export_bo_referred_entity(config_set)
        InstanceManagement::Core::DataExporter.new(target_account_id: config_set.target_cloned_instance.cloned_account_id, config_set: config_set, clone_flow: true).perform
      end

      Rails.logger.info("[MicroserviceFlowService] Invoke completed for itildesk for data ConfigSet ID=#{config_set.id}")
      update_service_status(config_set, monolithic_service_id, STATUS[:DATA_EXPORT_PROCESSED])
    end

    def update_service_status(config_set, monolithic_service_id, status)
      MicroserviceFlowService.update_microservice_status({
        config_set: config_set,
        service_id: monolithic_service_id,
        new_status: status
      })
    end

    def set_source_context(args)
      Account.fetch_by_id(args[:account_id]).make_current
      @config_set = InstanceManagement::ConfigSet.find_by(id: args[:config_set_id])
      Workspace.find_by(display_id: @config_set.workspace_id).make_current
      Account.current.users.find_by(id: @config_set.created_by).make_current
      ActsAsTenant.current_tenant = Account.current
    end
  end
end

# Description: Worker to check and mark microservices as failed if they have timed out during clone operation
# Location: components/instance_management/app/workers/instance_management/microservice_clone_timeout_worker.rb
# frozen_string_literal: true
module InstanceManagement
  class MicroserviceCloneTimeoutWorker < BaseWorker
    include InstanceManagementClient::RedisUtil
    include InstanceManagement::InternalInstanceConfig::Constants

    sidekiq_options queue: :im_clone_data

    TIMEOUT_DURATION = 30.minutes

    def perform(_args)
      @monolithic_service_id = InstanceService.itil_desk_service.pick(:id)
      Sharding.run_on_all_shards do
        timed_out_config_sets.find_each do |config_set|
          begin
            Account.fetch_by_id(config_set.account_id)&.make_current
            User.find_by(id: config_set.created_by)&.make_current
            check_and_mark_timeouts_for(config_set)
          rescue => e
            Rails.logger.error "[SANDBOX_SDK] Error occurred while checking for microservice clone timeout: #{e.message} :: #{e.backtrace.join("\n")}"
          ensure
            Account.reset_current
            User.reset_current
          end
        end
      end
    end

    private

    def timed_out_config_sets
      InstanceManagement::ConfigSet.where(operation_type: :export_set, status: [InstanceManagement::ConfigSet.statuses[:in_progress], InstanceManagement::ConfigSet.statuses[:initiated]]).where('source_account_id IS NOT NULL AND target_account_id IS NOT NULL AND source_instance_id IS NOT NULL AND target_instance_id IS NOT NULL')
    end

    def check_and_mark_timeouts_for(config_set)
      config_set.additional_data ||= {}
      ms_meta = config_set.additional_data['microservices_meta'] || {}

      ms_meta.each do |service_id, ms|
        next if service_id == @monolithic_service_id

        if ms['status'] == STATUS[:DATA_EXPORT_STARTED] || ms['status'] == STATUS[:DATA_EXPORTED]
          handle_timeout_for_service(ms, config_set, service_id, CLONE_TYPES[:CONFIGURATION_DATA], STATUS[:DATA_EXPORT_PROCESSED])
        elsif ms['status'] == STATUS[:CONFIGURATION_SYNC_STARTED]
          handle_timeout_for_service(ms, config_set, service_id, CLONE_TYPES[:CONFIGURATION_META], STATUS[:CONFIGURATION_SYNCED])
        end
      end

      config_set.additional_data['microservices_meta'] = ms_meta
      config_set.save!
    end

    def handle_timeout_for_service(micro_service, config_set, service_id, type, status)
      return unless timed_out?(config_set, service_id, type)

      Rails.logger.error "[SANDBOX_SDK] Microservice failed to mark export_complete for configuration_meta service_id: #{service_id}"
      mark_as_failed(micro_service, type)
      config_set.microservice_status_update = status
    end

    def timed_out?(config_set, service_id, clone_type)
      last_activity_timestamp = get_last_activity_time(config_set.account_id, config_set.id, service_id, clone_type)
      return true if last_activity_timestamp.zero?

      last_activity_time = Time.zone.at(last_activity_timestamp)
      (Time.zone.now.utc - last_activity_time) > TIMEOUT_DURATION
    end

    def mark_as_failed(microservice_meta, clone_type)
      microservice_meta['status'] = STATUS[:FAILED]
      microservice_meta['last_error'] = "Timed out waiting for microservice clone ack for #{clone_type}"
    end
  end
end

# frozen_string_literal: true
module Asset
  class ListJamfDevices < BaseWorker
    sidekiq_options queue: :jamf_device_updater
    include Redis::IntegrationsRedis
    include Asset::Channel::JamfSyncStatusHelper

    def perform(args)
      begin
        initialize_sync_process(args)
        process_devices_sync(args)
      rescue => e
        handle_sync_exception(args, e)
        raise e
      end
    end

    private

    def initialize_sync_process(args)
      @has_devices_to_sync = false
      reset_sync_jobs_counter(Account.current.id, args[:config_id])
    end

    def process_devices_sync(args)
      fetch_devices(args[:credential_id], args[:config_id], args[:overwrite_user_and_department])
      set_sync_status(Account.current.id, args[:config_id], SYNC_STATUS['COMPLETED']) unless @has_devices_to_sync
    end

    def handle_sync_exception(args, exception)
      Rails.logger.error "Exception ocurred in ListJamfDevices worker for config_id:#{args[:config_id]} of account_id:#{Account.current.id} : #{exception} - #{exception.backtrace[0..3].join("\n")}"
      set_sync_status(Account.current.id, args[:config_id], SYNC_STATUS['FAILED'])
    end

    def fetch_devices(credential_id, config_id, overwrite_user_and_department)
      jamf_adapter = Integrations::JamfAdapter.new(nil, credential_id, overwrite_user_and_department)
      [Integrations::JamfAdapter::JAMF_TYPES[:computers], Integrations::JamfAdapter::JAMF_TYPES[:mobile_devices]].each do |type|
        devices = jamf_adapter.fetch_devices(type)
        return unless devices.is_a?(Array)
        @has_devices_to_sync = true
        enqueu_populate_devices_job(type, devices, credential_id, config_id, overwrite_user_and_department)
      end
    end

    def enqueu_populate_devices_job(type, devices, credential_id, config_id, overwrite_user_and_department)
      devices.in_groups_of(25, false) do |device_group|
        increment_sync_jobs_counter(Account.current.id, config_id)
        SidekiqWorker.enqueue(Asset::PopulateJamfDevices, {
              account_id: Account.current.id,
              devices: device_group,
              type: type,
              bulk_update: true,
              credential_id: credential_id,
              config_id: config_id,
              overwrite_user_and_department: overwrite_user_and_department
        })
      end
    end
  end
end

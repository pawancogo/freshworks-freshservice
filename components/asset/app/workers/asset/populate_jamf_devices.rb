# frozen_string_literal: true
module Asset
  class PopulateJamfDevices < BaseWorker
    sidekiq_options queue: :jamf_device_updater
    include Redis::IntegrationsRedis
    include Asset::Channel::JamfSyncStatusHelper

    def perform(args)
      begin
        Current::MigrationQueue.enable_migration_queue!
        account_id = Account.current.id
        credential_id = args[:credential_id]
        config_id = args[:config_id]
        jamf_adapter = Integrations::JamfAdapter.new(nil, credential_id, args[:overwrite_user_and_department])
        args[:devices].each do |device|
          jamf_adapter.update_device(args[:type], device)
        end
        update_sync_status(account_id, config_id)
      rescue => e
        Rails.logger.error("Exception ocurred in PopulateJamfDevices worker for config_id:#{config_id} of account_id:#{account_id} : #{e} - #{e.backtrace[0..3].join("\n")}")
        NewRelic::Agent.notice_error(e, { description: "Exception ocurred in PopulateJamfDevices worker for config_id:#{config_id} of account_id:#{account_id}}" })
        set_sync_status(account_id, config_id, SYNC_STATUS['FAILED'])
        raise e
      end
    end

    private

    def update_sync_status(account_id, config_id)
      counter = decrement_sync_jobs_counter(account_id, config_id)
      set_sync_status(account_id, config_id, SYNC_STATUS['COMPLETED']) if counter == 0 && (get_sync_status(account_id, config_id) != SYNC_STATUS['FAILED'])
    end
  end
end

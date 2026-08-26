# frozen_string_literal: true
module InstanceManagement
  class SelectiveSyncWorker < BaseWorker
    sidekiq_options queue: :im_sync_data, retry: 3

    def perform(args)
      Rails.logger.tagged("IM_SELECTIVE_SYNC account_id:#{Account.current.id}, config_set_id: #{args[:config_set_id]} ") do
        InstanceManagement::Core::SelectiveSync.new.sync(args)
      end
    end
  end
end

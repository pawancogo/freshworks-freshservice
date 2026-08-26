# frozen_string_literal: true
module InstanceManagement
  class ReverseSyncWorker < BaseWorker
    sidekiq_options queue: :im_sync_data

    def perform(args)
      Rails.logger.tagged("ImReverseSyncWorker account_id:#{Account.current.id}") do
        InstanceManagement::Helper::ReverseSyncUtility.new(args).perform
      end
    end
  end
end

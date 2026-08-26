# frozen_string_literal: true

module FeatureManagement
  class AccountSyncWorker < BaseWorker
    sidekiq_options queue: :feature_management_portal, retry: 3

    def self.enqueue(args = {})
      SidekiqWorker.enqueue(self, args)
    end

    def self.global_enqueue(args = {})
      GlobalSidekiqWorker.enqueue(self, args)
    end

    def perform(args)
      AccountSyncService.new(args).call
    end
  end
end

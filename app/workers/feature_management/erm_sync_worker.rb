# frozen_string_literal: true
module FeatureManagement
  class ErmSyncWorker < BaseWorker
    sidekiq_options queue: :feature_management_portal, retry: 3

    def self.enqueue(args = {})
      SidekiqWorker.enqueue(self, args)
    end

    def self.global_enqueue(args = {})
      GlobalSidekiqWorker.enqueue(self, args)
    end

    def perform(args)
      Rails.logger.info("ErmSyncWorker calling Erm::FeatureManagement::ErmEnablementService with args: #{args}")
      Erm::FeatureManagement::ErmEnablementService.new.perform(args)
    end
  end
end

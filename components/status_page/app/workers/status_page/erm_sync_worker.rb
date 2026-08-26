# frozen_string_literal: true

module StatusPage
  class ErmSyncWorker < BaseWorker
    sidekiq_options queue: :status_page_sync, retry: 1

    def self.enqueue(args = {})
      SidekiqWorker.enqueue(self, args)
    end

    def self.global_enqueue(args = {})
      GlobalSidekiqWorker.enqueue(self, args)
    end

    def perform(args)
      ErmEnablementService.new.perform(args)
    end
  end
end

# frozen_string_literal: true

module WorkflowService
  class OrchestrationCacheUpdater < BaseWorker
    sidekiq_options queue: :workflow_service_management, retry: 3

    def self.enqueue(args = {})
      SidekiqWorker.enqueue(self, args)
    end

    def perform(args)
      CacheUpdateService.new.perform(args)
    end
  end
end

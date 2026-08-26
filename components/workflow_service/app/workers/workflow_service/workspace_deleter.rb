# frozen_string_literal: true

module WorkflowService
  class WorkspaceDeleter < BaseWorker
    sidekiq_options queue: :workflow_service_management, retry: 3

    def self.enqueue(args)
      GlobalSidekiqWorker.enqueue(self, args)
    end

    def perform(args)
      DeleteWorkspaceService.new.perform(args)
    end
  end
end

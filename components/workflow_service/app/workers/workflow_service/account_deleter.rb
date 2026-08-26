# frozen_string_literal: true

module WorkflowService
  class AccountDeleter < BaseWorker
    sidekiq_options queue: :workflow_service_management, retry: 3

    def self.enqueue
      GlobalSidekiqWorker.enqueue(self, id: ::Account.current.id)
    end

    def perform(args)
      DeleteAccountService.new.perform(args)
    end
  end
end

# frozen_string_literal: true

module WorkflowService
  class AccountCreator < BaseWorker
    sidekiq_options queue: :workflow_service_management, retry: 3

    def self.enqueue(args = {})
      SidekiqWorker.enqueue(self, args)
    end

    def perform(args)
      RegisterAccountService.new.perform(args)
    end
  end
end

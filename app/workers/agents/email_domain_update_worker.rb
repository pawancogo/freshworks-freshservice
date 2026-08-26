# frozen_string_literal: true

module Agents
  class EmailDomainUpdateWorker < BaseWorker
    sidekiq_options queue: :agent_update, retry: 1

    def perform(args)
      execute_on_db do
        ::Agents::EmailDomainUpdateService.call(email_domain: args[:email_domain], user_id: args[:user_id])
      end
    end
  end
end

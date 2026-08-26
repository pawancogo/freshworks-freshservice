# frozen_string_literal: true

module Workato
  class AccountDeleter < BaseWorker
    sidekiq_options queue: :workato, retry: 3

    def self.enqueue(account_id)
      GlobalSidekiqWorker.enqueue(self, account_id: account_id)
    end

    def perform(args)
      account_id = args[:account_id]
      client.delete_tenant(id: account_id)
    end

    private

    def client
      @client = Workato::Client.new
    end
  end
end

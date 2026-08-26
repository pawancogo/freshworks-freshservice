# frozen_string_literal: true

module Ams
  class AccountUpdater < BaseWorker
    sidekiq_options queue: :ams_sync, retry: 3

    def self.enqueue(args = {})
      SidekiqWorker.enqueue(self, args)
    end

    def self.global_enqueue(args = {})
      GlobalSidekiqWorker.enqueue(self, args)
    end

    def perform(args)
      UpdateAccountService.new.perform(args)
    end
  end
end


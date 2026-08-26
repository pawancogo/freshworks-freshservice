# frozen_string_literal: true

module Ams
  class ForgetUser < BaseWorker
    sidekiq_options queue: :ams_user_sync, retry: 3

    def self.enqueue(user_id)
      SidekiqWorker.enqueue(self, user_id: user_id)
    end

    def perform(args)
      ForgetUserService.new(user_id: args[:user_id]).perform
    end
  end
end

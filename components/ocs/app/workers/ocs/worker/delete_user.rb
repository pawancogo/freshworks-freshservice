# frozen_string_literal: true
module Ocs
  module Worker
    class DeleteUser < BaseWorker
      sidekiq_options queue: :ocs_user_sync, retry: 1

      def perform(args)
        Oncall::Api::User.delete(args[:product_user_id], Account.current.id)
      end

      def self.enqueue(args)
        SidekiqWorker.enqueue(self, args)
      end
    end
  end
end

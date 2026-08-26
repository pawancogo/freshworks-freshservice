# frozen_string_literal: true
module Ocs
  module Worker
    class UpdateUser < BaseWorker
      sidekiq_options queue: :ocs_user_sync, retry: 1

      def perform(args)
        args.delete(:current_user_id)
        Oncall::Api::User.update(args, args[:product_user_id], Account.current.id)
      end

      def self.enqueue(args)
        SidekiqWorker.enqueue(self, args)
      end
    end
  end
end

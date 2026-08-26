# frozen_string_literal: true
module Ocs
  module Worker
    class DeleteSchedule < BaseWorker
      sidekiq_options queue: :ocs_schedule_sync, retry: 1

      def perform(args)
        args.delete(:current_user_id)
        Oncall::Api::Schedule.delete(args[:schedule_id], Account.current.id)
      end

      def self.enqueue(args)
        SidekiqWorker.enqueue(self, args)
      end
    end
  end
end

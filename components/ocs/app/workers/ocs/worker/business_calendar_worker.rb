# frozen_string_literal: true
module Ocs
  module Worker
    class BusinessCalendarWorker < BaseWorker
      sidekiq_options queue: :ocs_sync, retry: 1

      def perform(args)
        BusinessCalendarService.new(args).process
      end

      def self.enqueue(args)
        SidekiqWorker.enqueue(self, args)
      end
    end
  end
end

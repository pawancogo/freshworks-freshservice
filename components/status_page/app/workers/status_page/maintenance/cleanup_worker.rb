# frozen_string_literal: true

module StatusPage
  module Maintenance
    class CleanupWorker < BaseWorker
      sidekiq_options queue: :status_page_cleanup, retry: 3

      def self.enqueue(status_page_id: nil)
        SidekiqWorker.enqueue(self, status_page_id: status_page_id)
      end

      def perform(args)
        StatusPage::Maintenance::CleanupService.call(status_page_id: args[:status_page_id])
      end
    end
  end
end

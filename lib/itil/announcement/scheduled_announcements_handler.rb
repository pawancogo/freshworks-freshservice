# frozen_string_literal: true

module Itil
  class Announcement
    class ScheduledAnnouncementsHandler
      def initialize(params:)
        @params = params
        @account = Account.current
      end

      def call
        schedule_emails
        schedule_slack
      end

      private

      def schedule_emails
        SidekiqWorker.enqueue(Itil::Announcement::EmailWorker, @params)
      end

      def schedule_slack
        SidekiqWorker.enqueue(Itil::Announcement::SlackWorker, @params)
      end
    end
  end
end

# frozen_string_literal: true
module ServiceBot
  module Msteams
    class CollabMeetingNotificationWorker < BaseWorker
      sidekiq_options queue: :collaboration_meeting_notification
      def perform(args)
        ServiceBot::Msteams::Notifications::TicketMeetingNotification.new(args).call
      end
    end
  end
end

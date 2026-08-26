# frozen_string_literal: true

module Itil
  class Announcement
    class SlackWorker < BaseWorker
      sidekiq_options queue: :activate_announcements

      def perform(args)
        Itil::Announcement::SlackHandler.new(params: args).call
      end
    end
  end
end

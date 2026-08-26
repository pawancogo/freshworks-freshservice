# frozen_string_literal: true

module Itil
  class Announcement
    class EmailWorker < BaseWorker
      sidekiq_options queue: :activate_announcements

      def perform(args)
        Itil::Announcement::EmailHandler.new(params: args).call
      end
    end
  end
end

# frozen_string_literal: true
module ServiceBot
  module Msteams
    class CollaborationThreadMessageWorker < BaseWorker
      sidekiq_options queue: :collaboration_thread_message
      def perform(args)
        begin
          set_current_user(args)
          ServiceBot::Collaboration::SendThreadMessage.new(args).call
        rescue => e
          Rails.logger.error "exception is #{e.message}"
        ensure
          User.reset_current_user
        end
      end
    end
  end
end

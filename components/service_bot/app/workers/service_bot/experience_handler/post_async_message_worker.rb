# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    class PostAsyncMessageWorker < BaseWorker
      sidekiq_options queue: :freshchannel_config, retry: 1

      def perform(args)
        args = args.with_indifferent_access
        post_message_to_channels(args[:params])
      end

      private

      def post_message_to_channels(payload)
        sleep(1)
        ServiceBot::Actions::PostMessage.new(payload: payload).call
      end
    end
  end
end

# frozen_string_literal: true
module ServiceBot
  module Message
    class NotificationsWorker < BaseWorker
      sidekiq_options queue: :freshchannel_message
      CHANNEL_HANDLER = {
        SLACK: ServiceBot::Message::Slack::Notifier,
        MS_TEAMS: ServiceBot::Message::Msteams::Notifier,
        GCHAT: ServiceBot::Message::Gchat::Notifier
      }.with_indifferent_access

      CHANNEL_HANDLER.default = ServiceBot::Message::Default

      def perform(args)
        CHANNEL_HANDLER[args[:channel_type]].new(params: args.with_indifferent_access).call
      end
    end
  end
end

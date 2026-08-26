# frozen_string_literal: true
module ServiceBot
  module Message
    module Slack
      class NotificationsWorker < BaseWorker
        sidekiq_options queue: :freshchannel_message

        MESSAGE_HANDLER = {
          va_not_configured: ServiceBot::Message::Slack::VaNotConfigured
        }.with_indifferent_access
        MESSAGE_HANDLER.default = ServiceBot::Message::Slack::Default

        def perform(args)
          args.deep_symbolize_keys!
          MESSAGE_HANDLER[args[:handler]].new(params: args).call
          track_metrics(args)
        end

        private

        def track_metrics(args)
          VirtualAgent::Metrics.new(type: 'va_not_configured', params: args, source: :slack).call
        end
      end
    end
  end
end

# frozen_string_literal: true
module ServiceBot
  module Message
    module Gchat
      class Notifier
        MESSAGE_HANDLER = {
          va_not_configured: ServiceBot::Message::Gchat::VaNotConfigured
        }.with_indifferent_access
        MESSAGE_HANDLER.default = ServiceBot::Message::Gchat::Default

        def initialize(params:)
          @params = params
        end

        def call
          MESSAGE_HANDLER[@params[:handler]].new(params: @params).call
          track_metrics(@params)
        end

        private

        def track_metrics(args)
          VirtualAgent::Metrics.new(type: 'va_not_configured', params: args, source: :gchat).call
        end
      end
    end
  end
end

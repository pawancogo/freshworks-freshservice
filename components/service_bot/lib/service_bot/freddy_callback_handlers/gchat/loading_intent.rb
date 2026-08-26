# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      class LoadingIntent
        def initialize(params:)
          @params = params
        end

        # Streaming is always-on for gchat (no feature flag) and runs in every scope
        # (DM + group). The only gate is +message_already_sent?+ which prevents re-enqueuing
        # a typing stream when the final answer has already been posted.
        def call
          return if message_already_sent?
          SidekiqWorker.enqueue(ServiceBot::LoadingIntentWorker, params: @params.with_indifferent_access)
        end

        private

        def message_already_sent?
          ServiceBot::LoadingEvent.new(channel_context: @params[:channel_context]).message_already_sent?
        end
      end
    end
  end
end

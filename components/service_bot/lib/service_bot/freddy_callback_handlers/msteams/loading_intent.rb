# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Msteams
      class LoadingIntent
        include ServiceBot::Message::Scope
        def initialize(params:)
          @params = params
        end

        def call
          return if group_scope? || message_already_sent?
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

# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    class FreddyContextSwitchEvent
      def initialize(params:)
        @params = params
      end

      # post this when context switch happens from Channel to DM, so that freddy can update the context
      def call
        return unless chatgpt_enabled?
        SidekiqWorker.enqueue(ServiceBot::FreddyContextSwitchWorker, params: @params.slice(:conversation_id, :channel_context))
      end

      private

      def chatgpt_enabled?
        Account.current.va_summarize_enabled? && (slack_conversational_support_enabled? || teams_conversational_support_enabled? || gchat_enabled?)
      end

      def slack_conversational_support_enabled?
        @params[:channel_context][:channel_type].eql?('SLACK') && Account.current.conversational_support_in_slack_channel?
      end

      def teams_conversational_support_enabled?
        @params[:channel_context][:channel_type].eql?('MS_TEAMS') && Account.current.conversational_support_in_msteams_channel?
      end

      def gchat_enabled?
        @params[:channel_context][:channel_type].eql?('GCHAT')
      end
    end
  end
end

# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    class SolutionSuggestionsFeedback
      include ServiceBot::ExperienceHandler::Slack::ModalStateHelper
      include ServiceBot::ExperienceHandler::Msteams::PayloadHelper
      include ServiceBot::ExperienceHandler::Portal::Concerns::FeedbackDedupConcern
      include ServiceBot::ExperienceHandler::Gchat::ChannelContext
      # GChat-only sync thank-you flow lives in its own module so this class
      # stays focused on cross-channel dispatch (Slack/MS Teams/GChat). See
      # +ServiceBot::ExperienceHandler::Gchat::SolutionSuggestionsFeedback::ThankYouMessage+.
      include ServiceBot::ExperienceHandler::Gchat::SolutionSuggestionsFeedback::ThankYouMessage
      include ServiceBot::EventHandlers::Concerns::ChatAiAgentChannelConcern

      SERVICE_BOT_APPS = {
        SLACK: {
          action_id: -> (params) { params.dig(:action_block, :action_id) },
        },
        MS_TEAMS: {
          action_id: -> (params) { params.dig(:action_block, :payload, :value, :action_id) },
        },
        GCHAT: {
          action_id: -> (params) { params.dig(:action_block, :action_id) }
        },
      }.with_indifferent_access

      def initialize(params:)
        @params = params
        @account = Account.current
      end

      def call
        enqueue_handler
        send_feedback_to_a3
        send_feedback_to_freddy
        add_emoji_to_thread
        gchat_thank_you_response_or_empty
      end

      private

      def enqueue_handler
        SidekiqWorker.enqueue(solution_feedback_async_worker, params: @params.merge(current_user_id: User.current.id))
      end

      def solution_feedback_async_worker
        ServiceBot::ExperienceHandler::SolutionSuggestionsFeedbackWorker
      end

      def send_feedback_to_a3
        return unless chat_ai_agent_deployed_in_account_level?
        return if a3_feedback_already_sent?

        ServiceBot::A3::FeedbackApi.new(payload: a3_feedback_payload).call
        mark_a3_feedback_sent!
      end

      def a3_feedback_payload
        ServiceBot::A3::FeedbackPayloadBuilder.new(params: normalized_params_for_a3_feedback).build
      end

      def a3_feedback_key
        @a3_feedback_key ||= Redis::RedisKeys::A3_FEEDBACK_SENT % {
          account_id: Account.current.id,
          conversation_id: conversation_id,
          user_id: User.current.id,
          channel_type: @params[:channel_type].to_s.downcase,
          uuid: freddy_trace_id.presence || 'none'
        }
      end

      def send_feedback_to_freddy
        return if chat_ai_agent_deployed_in_account_level?

        ServiceBot::Freddy::Feedback.new(trace_id: freddy_trace_id, params: feedback_params, property: :solution_suggestions_feedback).call
      end

      def feedback_params
        { event_source: ServiceBot::EVENT_SOURCE[@params[:channel_type].downcase.to_sym], is_helpful: helpful?, conversation_id: conversation_id }
      end

      def helpful?
        action_id.in?(%w(
          FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES
          FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES
          FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES
          FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES
          FS_SERVICE_BOT_GCHAT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES
          FS_SERVICE_BOT_GCHAT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES
        ))
      end

      def action_id
        SERVICE_BOT_APPS[@params['channel_type']][:action_id].call(@params)
      end

      def add_emoji_to_thread
        return if @params[:channel_type] == 'MS_TEAMS' or !helpful? or @params[:channel_type] == 'GCHAT'
        ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper.new(params: @params, emoji_name: 'thumbsup').call
      end

      def conversation_id
        slack_button_action_value['conversation_id'] || teams_payload_value&.dig('conversation_id')
      end

      def freddy_trace_id
        slack_button_action_value['trace_id'].presence || teams_payload_value&.dig('trace_id').presence
      end

      def slack_button_action_value
        @slack_button_action_value ||= button_action_value
      end

      def teams_payload_value
        @teams_payload_value ||= payload_value
      end

      def normalized_params_for_a3_feedback
        case @params[:channel_type].to_s.downcase
        when 'slack'
          slack_button_action_value.with_indifferent_access
        when 'ms_teams'
          payload_value.with_indifferent_access.merge(
            reply_to_id: view_id
          ).compact
        else
          {}.with_indifferent_access
        end
      end
    end
  end
end

# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module PolicyViolation
      include ServiceBot::Message::Slack::StreamingMessageHandler
      def responsible_ai_policy_violation?
        status.eql?('RESPONSIBLE_AI_POLICY_VIOLATION')
      end

      def status
        @params[:responses].first.dig(:intent_meta, :status)
      end

      def policy_violation_payload
        ServiceBot::Actions::MessagePayloadFactory.new(
          context: Account.current.mee_slack_streaming? ? channel_context : @params[:channel_context],
          template: :simple_message,
          template_params: { message: policy_violation_message }
        )
      end

      def v1_policy_violation_payload
        ServiceBot::Message::PayloadFactory.new(template: :simple_message_text, values: {
          message: policy_violation_message
        }, to: ServiceBot.email_from_params(@params), params: @params).call
      end

      def policy_violation_message
        I18n.t('answer_bot.templates.policy_violation')
      end
    end
  end
end

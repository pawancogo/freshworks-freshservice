# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module AttachmentSummaryHandler
      include ServiceBot::Message::Scope
      include ServiceBot::Message::PayloadTypeResolver
      include ServiceBot::Message::Slack::StreamingMessageHandler

      def attachment_processing_status
        freddy_response.dig(:intent_meta, :attachment_processing_summary, :status)
      end

      def handle_attachment_processing_status
        return if all_attachments_processed? || unprocessed_attachments.empty?
        slack_streaming_enabled? ? post_or_update_message(payload) : ServiceBot::Actions::PostMessage.new(payload: teams_payload).call
      end

      def all_attachments_processed?
        attachment_processing_status.eql?("ALL")
      end

      def unprocessed_attachments
        freddy_response.dig(:intent_meta, :attachment_processing_summary, :unprocessed_attachments) || []
      end

      private

      def teams_payload
        teams_streaming_enabled? ? dm_or_streaming_payload(template: template, template_params: { message: message }) : payload
      end

      def payload
        ServiceBot::Actions::MessagePayloadFactory.new(
          context: channel_context_from_params,
          template: template,
          template_params: { message: message }
        ).public_send(payload_type)
      end

      def message
        attachment_processing_status.eql?("PARTIAL") ? I18n.t("answer_bot.templates.attachments_partially_processed") : I18n.t("answer_bot.templates.attachments_processing_error")
      end

      def payload_type
        if slack?
          group_scope? ? :channel_payload : :dm_payload
        else
          group_scope? ? :teams_channel_payload : :teams_dm_payload
        end
      end

      def template
        slack? ? :simple_message : :simple_message_msteams
      end

      def channel_context_from_params
        slack_streaming_enabled? ? channel_context : @params.dig(:channel_context)
      end

      def slack?
        @params.dig(:channel_context, :channel_type).eql?('SLACK')
      end

      def teams_streaming_enabled?
        Account.current.mee_msteams_streaming? && !slack? && dm_scope?
      end

      def slack_streaming_enabled?
        Account.current.mee_slack_streaming? && slack? && dm_scope?
      end
    end
  end
end

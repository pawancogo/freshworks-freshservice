# frozen_string_literal: true

module ServiceBot
  module Services
    class AutoTicketReplyCreator
      include ServiceBot::Message::Slack::AutoTicketCreationMethods
      include ServiceBot::Services::Concerns::AutoTicketAttachmentHandler

      def initialize(params:)
        @params = params
      end

      def call
        return if excluded_intent?
        return unless add_reply?
        add_ticket_reply
      end

      private

      def excluded_intent?
        %w[static_actions loading error].include?(intent_type.to_s)
      end

      def add_ticket_reply
        return unless va_auto_incident_creation_enabled? && auto_ticket.present?
        note = auto_ticket.notes.build(auto_ticket_note_attributes(bot: false, reply: note_body_html))
        associate_attachments_to_model(note)
        note.save_note
      rescue => e
        Rails.logger.error("Failed to save note to auto ticket #{auto_ticket.display_id}: #{e.message}")
      end

      def add_reply?
        !parent_message? && va_auto_incident_creation_enabled? && slack_thread.present? && (cleaned_reply_text.present? || processed_attachments.present?)
      end

      def reply_text
        @params.dig(:channel_context, :markdown_text) || @params.dig(:query_text)
      end

      def cleaned_reply_text
        @_cleaned_reply_text ||= reply_text.to_s.gsub(ServiceBot::SLACK_ARCHIVE_LINK_REGEX, '').strip
      end

      def note_body_html
        MarkdownUtils.markdown_to_html(cleaned_reply_text)
      end

      def group_whitelist_state
        @params.dig(:channel_context, :group_whitelist_state) || 0
      end

      def parent_message?
        @params.dig(:channel_context, :is_parent_message).eql?(true)
      end

      def intent_type
        @params.dig(:responses, 0, :intent_type)
      end
    end
  end
end

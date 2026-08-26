# frozen_string_literal: true

module ServiceBot
  class VirtualAgentTicketReply
    def initialize(params:)
      @params = params
    end

    def call
      return if reply_text.blank?
      save_ticket_reply
    end

    private

    def save_ticket_reply
      add_reply.execute if add_reply.valid?
    end

    def add_reply
      @_add_reply ||= ServiceBot::Services::TicketReply.new(params: note_params, ticket: ticket, channel_type: @params[:channel_type], attachments: saved_attachments)
    end

    def ticket
      ServicebotThread.non_auto_ticket.find_by(thread_id: thread_id_for_lookup)&.threadable
    end

    def thread_id_for_lookup
      return @params[:channel_thread_id] unless gchat_channel?

      ::ServiceBot::Gchat::ThreadHelper.resolve_channel_thread_id(
        channel_message_id: @params[:channel_message_id],
        channel_thread_id: @params[:channel_thread_id]
      )
    end

    def gchat_channel?
      @params[:channel_type].to_s == 'GCHAT'
    end

    def note_params
      {
        note_body_attributes: {
          body_html: reply_text
        }
      }
    end

    def reply_text
      return @params.dig(:message, :content, :text) unless attachment_support_needed?
      ServiceBot::Utils::ConversationEntryBuilder.new(
          params: @params,
          entry: entry.with_indifferent_access,
          fs_attachments: saved_attachments
        ).send(:cleaned_message)
    end

    def entry
      {
        "message": ::ServiceBot::sanitize_all(@params.dig(:message, :content, :markdown_text)),
        "attachments": @params.dig(:message, :attachments) || []
      }
    end

    def saved_attachments
      return {} unless attachment_support_needed?
      @_attachments ||= ServiceBot::Utils::AttachmentRepository.new(params: context).saved_attachments
    end

    def context
      {
        channel_type: @params.dig(:channel_type),
        channel_unique_id: @params.dig(:client, :channel_unique_id),
        attachments: @params.dig(:message, :attachments) || []
      }
    end

    def attachment_support_needed?
      Account.current.mee_multi_modal_support? && @params.dig(:message, :attachments).present?
    end
  end
end

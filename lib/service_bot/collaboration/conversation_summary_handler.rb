# frozen_string_literal: true
module ServiceBot
  module Collaboration
    class ConversationSummaryHandler
      include ServiceBot::Collaboration::Utils
      include ServiceBot::Collaboration::FetchNConversations

      def initialize(params)
        @params = params
      end

      def call
        @conversation_body = stripped_conversations
        return Faraday::Response.new(status: 204, body: { message: :import_conversation_error }) if @conversation_body.blank?
        MlServiceProxy.new(request_method: :post, url: request_url, body: request_body, additional_headers: additional_headers).call
      end

      private

      def request_url
        ServiceBot::Collaboration::Constants::CONVERSATION_SUMMARY_URL
      end

      def request_body
        {
          ticket_id: @params[:context_id],
          target_lang: User.current.language,
          conversations: @conversation_body.reverse,
          context: {
            channel_name: Ticket::FreddyTicketConstants::RTS_CHANNEL[:collab_conversation_summary] % { ticket_display_id: @params[:context_id], user_id: User.current.id },
            user_id: User.current.id,
            account_domain: Account.current.full_domain,
            context_type: Ticket::FreddyTicketConstants::CALLBACK_CONTEXT_TYPE[:conversation_summary],
            ti: @params[:request_id],
            thread_id: @params[:thread_id],
            tool: @params[:tool]
          }
        }
      end

      def stripped_conversations
        conversation_byte_size = 0
        conversations = fetch_conversations
        return conversations if conversations.blank?
        stripped_conversations_array = []
        conversations.each do |conversation|
          conversation = strip_markdown_from_message_body(conversation)
          conversation_byte_size += conversation['body'].size
          break if conversation_byte_size > Ticket::FreddyTicketConstants::CONTEXTUAL_COLLAB_SUMMARY_CONTENT_BYTESIZE
          stripped_conversations_array << { user_name: conversation['sender']['name'], body: conversation['body'] } if conversation['body'].present?
        end
        stripped_conversations_array
      end

      def additional_headers
        {
          'account-id': Account.current.id
        }
      end
    end
  end
end

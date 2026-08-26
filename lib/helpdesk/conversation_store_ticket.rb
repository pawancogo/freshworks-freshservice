# frozen_string_literal: true

module Helpdesk
  module ConversationStoreTicket
    def self.included(base)
      base.send :after_commit, :delete_conv_store_ticket, on: :destroy
    end

    def create_conv_store_ticket(options = {}, message)
      response = ConversationStore::Service.call(
        action: :create_conversation,
        conv: self,
        options: options,
        msg: message
      )
      update_conv_store_id(response, message) if response.success?
    end

    def delete_conv_store_ticket
      return unless conv_store_id

      ConversationStore::Service.call(
        action: :delete_conversation,
        conv_id: conv_store_id
      )
    end

    private

    def update_conv_store_id(response, message)
      schema_less_ticket.update(conv_store_id: response.body.dig('id'))
      message.schema_less_note.update_columns(text_nc02: message.schema_less_note.text_nc02.deep_merge(conv_store_id: response.body['messages'][0].dig('id')))
    end
  end
end

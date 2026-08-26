# frozen_string_literal: true

module Helpdesk
  module ConversationStoreNote
    def self.included(base)
      base.send :after_commit, :delete_conv_store_note, on: :destroy
    end

    def create_conv_store_note(options = {}, conv_id)
      return  notable.create_conv_store_ticket(options, self) unless notable.conv_store_id
      response = ConversationStore::Service.call(
        action: :create_message,
        conv_id: conv_id,
        msg: self,
        options: options
      )
      update_conv_store_id(response.body.dig('id')) if response.success?
    end

    def delete_conv_store_note
      return unless conv_store_id

      ConversationStore::Service.call(
        action: :delete_message,
        conv_id: notable.conv_store_id,
        msg_id: conv_store_id
      )
    end

    private

    def update_conv_store_id(conv_store_id)
      schema_less_note.update_columns(text_nc02: schema_less_note.text_nc02.deep_merge(conv_store_id: conv_store_id))
    end
  end
end

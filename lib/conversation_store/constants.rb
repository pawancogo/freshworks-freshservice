# frozen_string_literal: true

module ConversationStore
  module Constants
    NOTE_TRANSLATION_SCOPE = 'helpdesk_note_translations'
    TOKEN_EXPIRY_TIME = 15 # (in sec)
    TRUNCATED_TEXT_SIZE = 50
    # values maintained in conversation_store
    CREATED_BY_USER_TYPE = { user: 0, agent: 1, system: 2 }
    CONVERSATION_STATUS = { open: 0, in_progress: 1, closed: 2 }

    # API endpoints
    CONV_STORE_URL = "#{CONVERSATION_STORE_CONFIG[:endpoint]}/conv_store/v1/accounts"
    ENDPOINTS = {
      create_conversation: "#{CONV_STORE_URL}/%{account_id}/conversations",
      create_message: "#{CONV_STORE_URL}/%{account_id}/conversations/%{conversation_id}/messages",
      fetch_message: "#{CONV_STORE_URL}/%{account_id}/messages/%{message_id}",
      delete_message: "#{CONV_STORE_URL}/%{account_id}/conversations/%{conversation_id}/messages/%{message_id}",
      delete_conversation: "#{CONV_STORE_URL}/%{account_id}/conversations/%{conversation_id}",
      delete_account:  "#{CONV_STORE_URL}/%{account_id}/conversations"
    }
  end
end

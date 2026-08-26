# frozen_string_literal: true

module Rts
  class Client
    def initialize(rts_account_id: , rts_key:)
      @current_account = ::Account.current
      @rts_account_id = rts_account_id
      @rts_key = rts_key
    end
    def save_rts
      save_rts_info
    end

    private

    def save_rts_info
      chatbot_setting_object = build_chatbot_setting_object
      chatbot_setting_object.save
    end
    def build_chatbot_setting_object
      @current_account.build_chatbot_setting(chatbot_settings)
    end
    def chatbot_settings
      {
        rts_key: @rts_key,
        rts_account_id: @rts_account_id
      }
    end
  end
end

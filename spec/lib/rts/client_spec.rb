# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ::Rts::Client, type: :unit do
  describe '#save_rts' do
    it 'saves chatbot_setting with rts information', type: :service do
      chatbot_setting_object = double('ChatbotSetting')
      allow(Account.current).to receive(:build_chatbot_setting).and_return(chatbot_setting_object)

      expect(chatbot_setting_object).to receive(:save)

      rts = ::Rts::Client.new(rts_account_id: 123, rts_key: 'abc')
      rts.save_rts
    end
  end
end

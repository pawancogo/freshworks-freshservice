# frozen_string_literal: true

require 'rspec'
require 'spec_helper'
RSpec.describe Freddy::GenerativeAi::BaseHandler do
  include ChatbotSettingsHelper
  let(:default_params) do
    {
      "context": {
        "account_domain": "mock_domain",
        "user_id": 123,
        "ticket_id": 123,
        "context_type": "response_suggester",
        "channel_name": 'test_channel',
        "ti": "mock_ti"
      },
      generated_text: 'This is a response from ChatGPT'
    }
  end

  before_all do
    create_chatbot_setting unless @account.chatbot_setting
  end

  context 'BaseHandler Cases' do
    it 'RTS Send Message - Success Scenario' do
      allow_any_instance_of(RtsProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {success: true}))
      allow(User).to receive(:current).and_return(double('User', id: 123))
      described_class.new(params: default_params).call
    end

    it 'RTS Send Message - Failure Scenario' do
      allow_any_instance_of(RtsProxy).to receive(:call).and_return(Faraday::Response.new(status: 400, body: {success: false}))
      allow(User).to receive(:current).and_return(double('User', id: 123))
      described_class.new(params: default_params.merge(ti: SecureRandom.uuid)).call
    end
  end
end

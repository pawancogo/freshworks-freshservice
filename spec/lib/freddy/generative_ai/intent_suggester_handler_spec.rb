# frozen_string_literal: true

require 'rspec'
require 'spec_helper'
RSpec.describe Freddy::GenerativeAi::IntentSuggesterHandler do
  include ChatbotSettingsHelper
  let(:default_params) do
    {
      "context": {
        "account_domain": "mock_domain",
        "user_id": 123,
        "ticket_id": 123,
        "context_type": "follow_up",
        "channel_name": 'test_channel',
        "ti": "mock_ti",
        "lang": 'en'
      },
      generated_text: 'This is a response from ChatGPT',
      prompt_io_trace_id: "47325728763985"
    }
  end

  before_all do
    create_chatbot_setting unless @account.chatbot_setting
  end

  context 'intent based response Cases' do
    it 'Should not cache the value when errors are returned by ChatGPT' do
      allow_any_instance_of(RtsProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {success: true}))
      allow(User).to receive(:current).and_return(double('User', id: 123))
      described_class.new(params: default_params.merge(context_type: 'follow_up', error: {code: 400, message: 'ChatGPT unable to generate response'})).call
      redis_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:follow_up] % { account_id: @account.id, ticket_display_id: default_params[:ticket_id], user_id: default_params[:user_id] }
      expect($redis_others.get(redis_key)).to be_nil
    end

    it 'Should not cache the value when generated_text is empty when returned by ChatGPT' do
      allow_any_instance_of(RtsProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {success: true}))
      allow(User).to receive(:current).and_return(double('User', id: 123))
      described_class.new(params: default_params.merge(generated_text: '')).call
      redis_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:follow_up] % { account_id: @account.id, ticket_display_id: default_params[:context][:ticket_id], user_id: default_params[:context][:user_id] }
      expect($redis_others.get(redis_key)).to be_nil
    end

    it 'Should cache the value when errors are not returned by ChatGPT' do
      allow_any_instance_of(RtsProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {success: true}))
      allow(User).to receive(:current).and_return(double('User', id: 123))
      described_class.new(params: default_params).call
      redis_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:follow_up] % { account_id: @account.id, ticket_display_id: default_params[:context][:ticket_id], user_id: default_params[:context][:user_id] }
      expect(JSON.parse($redis_others.hgetall(redis_key)['en'])).to eq({"generated_text" => "This is a response from ChatGPT", "prompt_io_trace_id" => "47325728763985"})
    end
  end
end

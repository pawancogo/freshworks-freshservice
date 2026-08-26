# frozen_string_literal: true
require 'rspec'
RSpec.describe Freddy::GenerativeAi::CollabConversationSummaryHandler do
  include ChatbotSettingsHelper
  include Ticket::TicketsTestHelper

  let(:default_params) do
    {
      generated_text: 'This is a response from ChatGPT',
      context: {
        channel_name: 'test_channel',
        user_id: 123,
        account_domain: 'dummy_domain',
        ti: 123,
        context_type: 'conversation_summary',
        thread_id: 123,
        tool: 'ms_teams'
      }
    }
  end

  before_all do
    create_chatbot_setting unless @account.chatbot_setting
  end

  context 'when generated text is present' do
    it 'should send the response from freddy to rts with generated text' do
      @method_call_received = false
      allow_any_instance_of(RtsProxy).to receive(:call) do
        @method_call_received = true
        Faraday::Response.new(status: 200, body: {success: true})
      end
      @agent.make_current
      described_class.new(params: default_params).call
      expect(@method_call_received).to be_truthy
    end
  end

  context 'when generated text is not present' do
    it 'should send the response from freddy to rts without generated text' do
      @method_call_received = false
      allow_any_instance_of(RtsProxy).to receive(:call) do
        @method_call_received = true
        Faraday::Response.new(status: 200, body: {success: true})
      end
      @agent.make_current
      described_class.new(params: default_params.except(:generated_text)).call
      expect(@method_call_received).to be_truthy
    end
  end
end

# frozen_string_literal: true

require 'rspec'
require 'spec_helper'
RSpec.describe Freddy::GenerativeAi::ResponseSuggesterHandler do
  include ChatbotSettingsHelper
  let(:default_params) do
    {
      "context": {
        "account_domain": "mock_domain",
        "user_id": 123,
        "ticket_id": 123,
        "context_type": "response_suggester",
        "channel_name": 'test_channel',
        "ti": "mock_ti",
        "lang": 'en'
      },
      generated_text: 'This is a response from ChatGPT',
      prompt_io_trace_id: "47325728763985",
      message_id: 'mock_message_id',
      articles_used: [
        {
          "id": "123"
        },
        {
          "id": "456"
        }
      ]
    }
  end

  before_all do
    create_chatbot_setting unless @account.chatbot_setting
  end

  context 'ResponseSuggesterHandler Cases' do
    let(:metric_params) do
      {
        metric_type: 'cancelled_response',
        module_id: 123
      }
    end

    it 'sends copilot metrics if user has copilot abilities role' do
      user_double = double('User', id: 123, copilot_abilities_role?: true)
      allow(User).to receive(:current).and_return(user_double)

      # Spy on the included method in FreddyCopilotMetricsConcern
      handler = Copilot::ResponseSuggesterMetricsHandler.new(params: metric_params)
      expect(handler).to receive(:log_copilot_metrics).with(
        event_type: 'cancelled_response',
        context_type: 'response_suggester',
        ticket_ids: 123,
        extra_params: metric_params
      )

      # Invoke private method indirectly
      handler.call
    end

    it 'does not send metrics if user does not have copilot abilities role' do
      user_double = double('User', id: 123, copilot_abilities_role?: false)
      allow(User).to receive(:current).and_return(user_double)

      handler = Copilot::ResponseSuggesterMetricsHandler.new(params: metric_params)
      expect(handler).not_to receive(:log_copilot_metrics)

      handler.call
    end

    it 'Should not cache the value when errors are returned by ChatGPT' do
      allow_any_instance_of(RtsProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {success: true}))
      allow(User).to receive(:current).and_return(double('User', id: 123))
      described_class.new(params: default_params.merge(context_type: 'response_suggester', error: {code: 400, message: 'ChatGPT unable to generate response'})).call
      redis_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:response_suggester] % { account_id: @account.id, ticket_display_id: default_params[:ticket_id], user_id: default_params[:user_id] }
      expect($redis_others.get(redis_key)).to be_nil
    end

    it 'Should not cache the value when generated_text is empty when returned by ChatGPT' do
      allow_any_instance_of(RtsProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {success: true}))
      allow(User).to receive(:current).and_return(double('User', id: 123))
      described_class.new(params: default_params.merge(generated_text: '')).call
      redis_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:response_suggester] % { account_id: @account.id, ticket_display_id: default_params[:context][:ticket_id], user_id: default_params[:context][:user_id] }
      expect($redis_others.get(redis_key)).to be_nil
    end

    it 'Should cache the value when errors are not returned by ChatGPT' do
      allow_any_instance_of(RtsProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {success: true}))
      allow(User).to receive(:current).and_return(double('User', id: 123))
      described_class.new(params: default_params).call
      redis_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:response_suggester] % { account_id: @account.id, ticket_display_id: default_params[:context][:ticket_id], user_id: default_params[:context][:user_id] }
      response = JSON.parse($redis_others.hgetall(redis_key)['en'])
      expect(response).to include(
                            'generated_text' => default_params[:generated_text],
                            'prompt_io_trace_id' => default_params[:prompt_io_trace_id]
                            )
    end
  end
end

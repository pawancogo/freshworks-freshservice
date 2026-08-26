# frozen_string_literal: true
require 'rspec'
require 'spec_helper'
RSpec.describe Freddy::GenerativeAi::TicketResolutionNotesHandler do
  include ChatbotSettingsHelper
  include Ticket::TicketsTestHelper

  let(:default_params) do
    {
      generated_text: 'This is a response from ChatGPT',
      prompt_io_trace_id: "47325728763985",
      context: {
        channel_name: 'test_channel',
        user_id: 123,
        ticket_id: 123,
        context_type: 'ticket_resolution_notes',
        lang: 'en'
      }
    }
  end

  before_all do
    create_chatbot_setting unless @account.chatbot_setting
  end

  context 'TicketResolutionNotesHandler Cases' do
    it 'Should not cache the value when errors are returned by ChatGPT' do
      allow_any_instance_of(RtsProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {success: true}))
      allow(User).to receive(:current).and_return(double('User', id: 123))
      described_class.new(params: default_params.merge(error: {code: 400, message: 'ChatGPT unable to generate response'})).call
      redis_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:ticket_resolution_notes] % { account_id: @account.id, ticket_display_id: default_params[:context][:ticket_id] }
      expect($redis_others.get(redis_key)).to be_nil
    end

    it 'Should not cache the value when generated_text is empty when returned by ChatGPT' do
      allow_any_instance_of(RtsProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {success: true}))
      allow(User).to receive(:current).and_return(double('User', id: 123))
      described_class.new(params: default_params.merge(generated_text: '')).call
      redis_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:ticket_resolution_notes] % { account_id: @account.id, ticket_display_id: default_params[:context][:ticket_id] }
      expect($redis_others.get(redis_key)).to be_nil
    end

    it 'Should cache the value when errors are not returned by ChatGPT' do
      allow_any_instance_of(RtsProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {success: true}))
      allow(User).to receive(:current).and_return(double('User', id: 123))
      described_class.new(params: default_params).call
      redis_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:ticket_resolution_notes] % { account_id: @account.id, ticket_display_id: default_params[:context][:ticket_id] }
      expect(JSON.parse($redis_others.hgetall(redis_key)['en'])).to eq({"generated_text" => "This is a response from ChatGPT", "prompt_io_trace_id" => "47325728763985"})
    end
  end
end

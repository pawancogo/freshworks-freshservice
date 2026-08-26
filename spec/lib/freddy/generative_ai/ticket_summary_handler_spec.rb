# frozen_string_literal: true

require 'rspec'
require 'spec_helper'
RSpec.describe Freddy::GenerativeAi::TicketSummaryHandler do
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
        context_type: 'ticket_summary',
        lang: 'en'
      }
    }
  end

  before_all do
    create_chatbot_setting unless @account.chatbot_setting
  end

  context 'TicketSummaryHandler Cases' do
    it 'Should not cache the value when errors are returned by ChatGPT' do
      allow_any_instance_of(RtsProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {success: true}))
      allow(User).to receive(:current).and_return(double('User', id: 123))
      described_class.new(params: default_params.merge(error: {code: 400, message: 'ChatGPT unable to generate response'}, context: default_params[:context].merge(native_mobile: true))).call
      redis_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:ticket_summary] % { account_id: @account.id, ticket_display_id: default_params[:context][:ticket_id] }
      expect($redis_others.get(redis_key)).to be_nil
    end

    it 'Should not cache the value when generated_text is empty when returned by ChatGPT' do
      allow_any_instance_of(RtsProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {success: true}))
      allow(User).to receive(:current).and_return(double('User', id: 123))
      described_class.new(params: default_params.merge(generated_text: '', context: default_params[:context].merge(native_mobile: true))).call
      redis_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:ticket_summary] % { account_id: @account.id, ticket_display_id: default_params[:context][:ticket_id] }
      expect($redis_others.get(redis_key)).to be_nil
    end

    it 'Should cache the value when errors are not returned by ChatGPT' do
      allow_any_instance_of(RtsProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {success: true}))
      allow(User).to receive(:current).and_return(double('User', id: 123))
      described_class.new(params: default_params.merge(context: default_params[:context].merge(native_mobile: true))).call
      redis_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:ticket_summary] % { account_id: @account.id, ticket_display_id: default_params[:context][:ticket_id] }
      expect(JSON.parse($redis_others.hgetall(redis_key)['en'])).to eq({"generated_text" => "This is a response from ChatGPT", "prompt_io_trace_id" => "47325728763985"})
    end

    it 'Should save ticket summary in cache when native is mobile' do
      allow_any_instance_of(RtsProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {success: true}))
      @agent.make_current
      ticket = create_ticket(ticket_params_hash)
      described_class.new(params: default_params.merge(context: {ticket_id: ticket.display_id, auto_resolution: true, lang: 'en', native_mobile: true})).call
      expect(ticket.reload.summary).to eq(default_params[:generated_text])
      redis_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:ticket_summary] % { account_id: @account.id, ticket_display_id: ticket.display_id }
      expect(JSON.parse($redis_others.hgetall(redis_key)['en'])).to eq({"generated_text" => "This is a response from ChatGPT", "prompt_io_trace_id" => "47325728763985"})
    end
    it 'Should save ticket summary when itsm_tkt_summary_upgrade is enabled' do
      allow_any_instance_of(RtsProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {success: true}))
      @agent.make_current
      ticket = create_ticket(ticket_params_hash)
      described_class.new(params: default_params.merge(context: {ticket_id: ticket.display_id, lang: 'en', user_id: @agent.id})).call
      expect(ticket.reload.summary).to eq(default_params[:generated_text])
    end
    it 'Should not call save_summary when itsm_tkt_summary_upgrade is enabled when generated text is empty' do
      allow_any_instance_of(RtsProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {success: true}))
      allow_any_instance_of(described_class).to receive(:generated_text).and_return('')
      @agent.make_current
      ticket = create_ticket(ticket_params_hash)
      handler = described_class.new(params: default_params.merge(context: {ticket_id: ticket.display_id, lang: 'en'}))
      handler.pre_process
      expect(handler).not_to receive(:save_summary)
    end
    it 'Should not call save_summary when itsm_tkt_summary_upgrade is enabled when errors is present' do
      allow_any_instance_of(RtsProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {success: true}))
      allow_any_instance_of(described_class).to receive(:errors).and_return(['some error'])
      @agent.make_current
      ticket = create_ticket(ticket_params_hash)
      handler = described_class.new(params: default_params.merge(context: {ticket_id: ticket.display_id, lang: 'en'}))
      handler.pre_process
      expect(handler).not_to receive(:save_summary)
    end
  end
end

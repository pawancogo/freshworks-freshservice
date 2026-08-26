# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::Unknown::Dm::ResultsNotFound, type: :controller do
  include Catalog::ItemHelper

  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  before { @agent.make_current }

  def params(options = {})
    {
      query_text: options[:query_text] || 'I have an issue',
      message_id: '24851e3d-c6a0-443d-a0c6-5a8939d4befa',
      conversation_id: 'a14cda08-37e5-488b-8617-ff890519a727',
      channel_context: {
        user_email: @agent.email,
        account_id: Account.current.id,
        channel_unique_id: 'gchat-1234',
        event_type: 'message_received',
        channel_type: 'GCHAT',
        channel_message_id: 'msg-123',
        scope: 'DM'
      },
      responses: [
        {
          intent_type: 'unknown',
          nlu_intent: 'unknown',
          intent_meta: { status: options[:status] },
          message_text: options[:message_text] || 'No results'
        }
      ]
    }.with_indifferent_access
  end

  before do
    allow(ServiceBot::Gchat::RaiseTicketPortalUrl).to receive(:build).and_return('https://example.com/raise')
    allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: 'success'))
    allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(
      double('PayloadFactory', dm_payload: { realm: 'gchat', user_email: 'agent@example.com' })
    )
    allow(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(double('ConvSummary', call: nil))
  end

  describe '#initialize' do
    it 'stores params' do
      handler = described_class.new(params: params)
      expect(handler.instance_variable_get(:@params)).not_to be_nil
    end
  end

  describe '#call' do
    it 'calls conv_summary_from_freddy and posts cant_find_anything message' do
      expect(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(double(call: nil))
      expect(ServiceBot::Actions::PostMessage).to receive(:new).once.and_return(double(call: 'ok'))
      described_class.new(params: params).call
    end
  end

  describe '#cant_find_anything_payload (private)' do
    it 'builds payload via MessagePayloadFactory with cant_find_anything_template_gchat and dm_payload' do
      p = params
      dm_payload = { body: { 'GCHAT' => {} }, realm: 'gchat' }
      expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
        context: p[:channel_context],
        template: :cant_find_anything_template_gchat,
        template_params: hash_including(
          scope: 'DM',
          message: I18n.t('answer_bot.templates.raise_a_ticket_message')
        )
      ).and_return(instance_double(ServiceBot::Actions::MessagePayloadFactory, dm_payload: dm_payload))

      handler = described_class.new(params: p)
      expect(handler.send(:cant_find_anything_payload)).to eq(dm_payload)
    end
  end

  describe '#message (private)' do
    it 'returns the raise_a_ticket i18n message' do
      handler = described_class.new(params: params)
      expect(handler.send(:message)).to eq(I18n.t('answer_bot.templates.raise_a_ticket_message'))
    end
  end
end

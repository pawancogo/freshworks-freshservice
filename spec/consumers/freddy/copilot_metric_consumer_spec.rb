# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Freddy::CopilotConsumer, type: :consumer do
  describe '#consume_message' do
    let(:current_user) { create_dummy_customer }
    let!(:account) { current_user.account }
    let(:model_properties) do
      {
        'ticket_summary_count' => 5,
        'ticket_translator_count' => 0,
        'reply_suggester_count' => 4,
        'resolution_notes_count' => 2,
        'article_generator_count' => 2,
        'kcr_count' => 0,
        'sts_count' => 2,
        'writing_assistant_count' => 2,
        'month' => '2026-01',
        'created_at' => '2026-01-21T06:39:00Z'
      }
    end
    let(:payload) { { 'model_properties' => model_properties } }
    let(:event) { 'fs_copilot_usage_metric' }

    subject(:consumer) { described_class.new }

    before do
      consumer.instance_variable_set(:@payload, payload)
      consumer.instance_variable_set(:@event, event)
      allow(Account).to receive(:current).and_return(account)
    end

    context 'when payload is valid' do
      it 'delegates to Karafka::Freddy::SyncService' do
        expect(Karafka::Freddy::SyncService).to receive(:call).with(event: event, payload: payload)
        consumer.consume_message
      end
    end

    context 'when payload is empty' do
      let(:payload) { {} }

      it 'still delegates to SyncService (metric service handles validation)' do
        expect(Karafka::Freddy::SyncService).to receive(:call).with(event: event, payload: payload)
        consumer.consume_message
      end
    end

    context 'when event is not allowed' do
      let(:event) { 'unknown_event' }

      it 'returns early and does not delegate to SyncService' do
        expect(Karafka::Freddy::SyncService).not_to receive(:call)
        consumer.consume_message
      end
    end
  end
end

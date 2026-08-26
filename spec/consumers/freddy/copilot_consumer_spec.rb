# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Freddy::CopilotConsumer, type: :unit do
  subject(:consumer) do
    described_class.allocate.tap do |obj|
      obj.instance_variable_set(:@event, event)
      allow(obj).to receive(:payload).and_return(payload)
    end
  end

  let(:payload) { { 'k' => 'v' } }
  let(:event) { 'fs_copilot_usage_metric' }

  describe '#consume_message' do
    it 'calls sync service for allowed payload types' do
      allow(Karafka::Freddy::SyncService).to receive(:call)

      consumer.consume_message

      expect(Karafka::Freddy::SyncService).to have_received(:call).with(event: event, payload: payload)
    end

    it 'does not call sync service for unknown payload types' do
      consumer.instance_variable_set(:@event, 'unknown_event')
      allow(Karafka::Freddy::SyncService).to receive(:call)

      consumer.consume_message

      expect(Karafka::Freddy::SyncService).not_to have_received(:call)
    end
  end

  describe '#allowed_payload_types' do
    it 'returns copilot event payload types' do
      expect(consumer.allowed_payload_types).to eq(Freddy::CopilotConstants::EVENT_PAYLOAD_TYPES)
    end
  end
end

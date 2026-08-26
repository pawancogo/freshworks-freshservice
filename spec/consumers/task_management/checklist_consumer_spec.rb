# frozen_string_literal: true

require 'rails_helper'

RSpec.describe TaskManagement::ChecklistConsumer, type: :consumer do
  describe '#consume_message' do
    subject(:consumer) { described_class.new }

    let!(:account) { create_test_account }
    let(:payload) do
      {
        'model_properties' => {
          'checklistable_type' => 'catalog_item',
          'checklistable_id' => '19'
        }
      }
    end

    before do
      account.make_current
      allow(Account.current).to receive(:esm_agent_checklist?).and_return(true)
    end

    context 'when event is allowed and esm_agent_checklist is enabled' do
      before do
        consumer.instance_variable_set(:@payload, payload)
        consumer.instance_variable_set(:@event, 'checklist_template_mapping_create')
      end

      it 'calls Karafka::TaskManagement::SyncService with event and payload' do
        expect(Karafka::TaskManagement::SyncService).to receive(:call).with(event: 'checklist_template_mapping_create', payload: payload)
        consumer.consume_message
      end
    end

    context 'when event is not in ALLOWED_PAYLOAD_TYPES' do
      before do
        consumer.instance_variable_set(:@payload, payload)
        consumer.instance_variable_set(:@event, 'unknown_event')
      end

      it 'does not call SyncService and returns nil' do
        expect(Karafka::TaskManagement::SyncService).not_to receive(:call)
        result = consumer.consume_message
        expect(result).to be_nil
      end
    end

    context 'when esm_agent_checklist? is false' do
      before do
        allow(Account.current).to receive(:esm_agent_checklist?).and_return(false)
        consumer.instance_variable_set(:@payload, payload)
        consumer.instance_variable_set(:@event, 'checklist_template_mapping_create')
      end

      it 'does not call SyncService and returns nil' do
        expect(Karafka::TaskManagement::SyncService).not_to receive(:call)
        result = consumer.consume_message
        expect(result).to be_nil
      end
    end

    context 'when event is checklist_template_mapping_update' do
      before do
        consumer.instance_variable_set(:@payload, payload)
        consumer.instance_variable_set(:@event, 'checklist_template_mapping_update')
      end

      it 'calls SyncService' do
        expect(Karafka::TaskManagement::SyncService).to receive(:call).with(event: 'checklist_template_mapping_update', payload: payload)
        consumer.consume_message
      end
    end

    context 'when event is checklist_template_mapping_destroy' do
      before do
        consumer.instance_variable_set(:@payload, payload)
        consumer.instance_variable_set(:@event, 'checklist_template_mapping_destroy')
      end

      it 'calls SyncService' do
        expect(Karafka::TaskManagement::SyncService).to receive(:call).with(event: 'checklist_template_mapping_destroy', payload: payload)
        consumer.consume_message
      end
    end
  end
end

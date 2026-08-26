# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Karafka::TaskManagement::SyncServiceFactory, type: :unit do
  describe '.build' do
    let(:event) { 'checklist_template_mapping_create' }
    let(:payload) { { 'model_properties' => { 'checklistable_type' => 'catalog_item', 'checklistable_id' => '19' } } }

    context 'when checklistable_type is catalog_item' do
      it 'returns CatalogItemHandler instance with event and payload' do
        handler = described_class.build(checklistable_type: 'catalog_item', event: event, payload: payload)

        expect(handler).to be_a(Karafka::TaskManagement::ChecklistableHandlers::CatalogItemHandler)
        expect(handler.instance_variable_get(:@event)).to eq(event)
        expect(handler.instance_variable_get(:@payload)).to eq(payload)
      end
    end

    context 'when checklistable_type is unknown' do
      it 'returns nil' do
        handler = described_class.build(checklistable_type: 'unknown_type', event: event, payload: payload)

        expect(handler).to be_nil
      end
    end
  end
end

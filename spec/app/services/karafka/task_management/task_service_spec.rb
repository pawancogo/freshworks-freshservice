# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Karafka::TaskManagement::TaskService, type: :unit do
  describe '#call' do
    let(:event) { 'checklist_template_mapping_create' }
    let(:payload) { { 'model_properties' => { 'checklistable_type' => 'catalog_item', 'checklistable_id' => '19' } } }
    let(:service) { described_class.new(event: event, payload: payload) }

    context 'when checklistable_type is catalog_item' do
      let(:handler_instance) { instance_double(Karafka::TaskManagement::ChecklistableHandlers::CatalogItemHandler) }

      before do
        allow(Karafka::TaskManagement::SyncServiceFactory).to receive(:build).with(
          checklistable_type: 'catalog_item',
          event: event,
          payload: payload
        ).and_return(handler_instance)
        allow(handler_instance).to receive(:call).and_return(nil)
      end

      it 'builds handler from factory and calls it' do
        service.call

        expect(Karafka::TaskManagement::SyncServiceFactory).to have_received(:build).with(
          checklistable_type: 'catalog_item',
          event: event,
          payload: payload
        )
        expect(handler_instance).to have_received(:call)
      end
    end

    context 'when checklistable_type is unknown (factory returns nil)' do
      let(:payload) { { 'model_properties' => { 'checklistable_type' => 'unknown_type', 'checklistable_id' => '1' } } }
      let(:service) { described_class.new(event: event, payload: payload) }

      before do
        allow(Karafka::TaskManagement::SyncServiceFactory).to receive(:build).with(
          checklistable_type: 'unknown_type',
          event: event,
          payload: payload
        ).and_return(nil)
      end

      it 'calls factory and does not call handler' do
        service.call

        expect(Karafka::TaskManagement::SyncServiceFactory).to have_received(:build)
      end
    end
  end

end

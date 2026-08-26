# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Karafka::TaskManagement::SyncService, type: :unit do
  describe '#call' do
    let(:event) { 'checklist_template_mapping_create' }
    let(:payload) { { 'model_properties' => { 'checklistable_type' => 'catalog_item', 'checklistable_id' => '19' } } }
    let(:service) { described_class.new(event: event, payload: payload) }

    context 'when the mapping service is built and called' do
      let(:mapping_service_instance) { instance_double(Karafka::TaskManagement::TaskService) }

      before do
        allow(Karafka::TaskManagement::TaskService).to receive(:new).with(event: event, payload: payload).and_return(mapping_service_instance)
        allow(mapping_service_instance).to receive(:call).and_return(nil)
      end

      it 'instantiates TaskService and calls call' do
        service.call

        expect(Karafka::TaskManagement::TaskService).to have_received(:new).with(event: event, payload: payload)
        expect(mapping_service_instance).to have_received(:call)
      end
    end
  end
end

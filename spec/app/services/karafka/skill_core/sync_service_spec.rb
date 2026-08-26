# frozen_string_literal: true

require 'rails_helper'
require 'karafka/skill_core/sync_service'

describe Karafka::SkillCore::SyncService, type: :service do
  describe '#call' do
    let(:event) { 'skill_create' }
    let(:payload) { { 'ticket_id' => 1, 'entities' => %w[macbook window], 'intent' => 'issue' } }
    let(:service) { described_class.new(event: event, payload: payload) }

    context 'when the factory returns a valid service' do
      let(:sync_service_instance) { instance_double(Karafka::SkillCore::SetTicketSkillService) }

      before do
        allow(Karafka::SkillCore::SyncServiceFactory).to receive(:build).with(event: event, payload: payload).and_return(sync_service_instance)
        allow(sync_service_instance).to receive(:call).and_return(:success)
      end

      it 'calls the service and returns the result' do
        result = service.call
        expect(result).to eq(:success)
        expect(Karafka::SkillCore::SyncServiceFactory).to have_received(:build).with(event: event, payload: payload)
        expect(sync_service_instance).to have_received(:call)
      end
    end

    context 'when the factory raises an error' do
      before do
        allow(Karafka::SkillCore::SyncServiceFactory).to receive(:build).with(event: event, payload: payload).and_raise(ArgumentError, 'Service error')
      end

      it 'raises an error if the service cannot be built' do
        expect { service.call }.to raise_error(ArgumentError, 'Service error')
      end
    end
  end
end

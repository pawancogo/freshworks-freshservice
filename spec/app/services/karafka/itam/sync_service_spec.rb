# frozen_string_literal: true

require 'rails_helper'
require 'karafka/itam/sync_service'

RSpec.describe Karafka::Itam::SyncService, type: :service do
  describe '#initialize' do
    let(:event) { 'd42_device_destroy' }
    let(:model) { { 'id' => 123, 'object_type' => 'device' } }

    it 'sets event attribute' do
      service = described_class.new(event: event, model: model)
      expect(service.event).to eq(event)
    end

    it 'sets model attribute' do
      service = described_class.new(event: event, model: model)
      expect(service.model).to eq(model)
    end

    it 'sets entity_name from model object_type' do
      service = described_class.new(event: event, model: model)
      expect(service.entity_name).to eq('device')
    end

    context 'with different object types' do
      it 'extracts entity_name for asset' do
        model = { 'id' => 123, 'object_type' => 'asset' }
        service = described_class.new(event: event, model: model)
        expect(service.entity_name).to eq('asset')
      end

      it 'extracts entity_name for resource' do
        model = { 'id' => 123, 'object_type' => 'resource' }
        service = described_class.new(event: event, model: model)
        expect(service.entity_name).to eq('resource')
      end

      it 'extracts entity_name for businessservice' do
        model = { 'id' => 123, 'object_type' => 'businessservice' }
        service = described_class.new(event: event, model: model)
        expect(service.entity_name).to eq('businessservice')
      end

      it 'extracts entity_name for part' do
        model = { 'id' => 123, 'object_type' => 'part' }
        service = described_class.new(event: event, model: model)
        expect(service.entity_name).to eq('part')
      end
    end

    context 'with nil or missing object_type' do
      it 'sets entity_name to nil when object_type is missing' do
        model = { 'id' => 123 }
        service = described_class.new(event: event, model: model)
        expect(service.entity_name).to be_nil
      end

      it 'sets entity_name to nil when object_type is nil' do
        model = { 'id' => 123, 'object_type' => nil }
        service = described_class.new(event: event, model: model)
        expect(service.entity_name).to be_nil
      end
    end
  end

  describe '#call' do
    let(:event) { 'd42_device_destroy' }
    let(:model) { { 'id' => 123, 'object_type' => 'device' } }
    let(:service) { described_class.new(event: event, model: model) }

    context 'when the factory returns a valid service' do
      let(:destroy_service_instance) { instance_double(Karafka::Itam::EntityDestroyService) }

      before do
        allow(Karafka::Itam::SyncServiceFactory).to receive(:build)
          .with(event: event, model: model)
          .and_return(destroy_service_instance)
        allow(destroy_service_instance).to receive(:call).and_return(:success)
      end

      it 'delegates to SyncServiceFactory.build' do
        service.call
        expect(Karafka::Itam::SyncServiceFactory).to have_received(:build)
          .with(event: event, model: model)
      end

      it 'calls the returned service' do
        service.call
        expect(destroy_service_instance).to have_received(:call)
      end

      it 'returns the result from the service call' do
        result = service.call
        expect(result).to eq(:success)
      end
    end

    context 'with different event types' do
      let(:archive_service_instance) { instance_double(Karafka::Itam::EntityArchiveService) }

      before do
        allow(Karafka::Itam::SyncServiceFactory).to receive(:build)
          .and_return(archive_service_instance)
        allow(archive_service_instance).to receive(:call).and_return(true)
      end

      it 'handles archive events' do
        service = described_class.new(event: 'd42_device_archive', model: model)
        result = service.call
        expect(result).to eq(true)
        expect(Karafka::Itam::SyncServiceFactory).to have_received(:build)
          .with(event: 'd42_device_archive', model: model)
      end

      it 'handles update events' do
        service = described_class.new(event: 'd42_device_update', model: model)
        service.call
        expect(Karafka::Itam::SyncServiceFactory).to have_received(:build)
          .with(event: 'd42_device_update', model: model)
      end

      it 'handles archive_destroy events' do
        service = described_class.new(event: 'd42_device_archive_destroy', model: model)
        service.call
        expect(Karafka::Itam::SyncServiceFactory).to have_received(:build)
          .with(event: 'd42_device_archive_destroy', model: model)
      end
    end

    context 'when the factory raises an error' do
      before do
        allow(Karafka::Itam::SyncServiceFactory).to receive(:build)
          .with(event: event, model: model)
          .and_raise(RuntimeError, 'Unknown event type')
      end

      it 'propagates the error' do
        expect { service.call }.to raise_error(RuntimeError, 'Unknown event type')
      end
    end

    context 'when the service raises an error during call' do
      let(:destroy_service_instance) { instance_double(Karafka::Itam::EntityDestroyService) }

      before do
        allow(Karafka::Itam::SyncServiceFactory).to receive(:build)
          .and_return(destroy_service_instance)
        allow(destroy_service_instance).to receive(:call)
          .and_raise(StandardError, 'Service execution failed')
      end

      it 'propagates the error' do
        expect { service.call }.to raise_error(StandardError, 'Service execution failed')
      end
    end

    context 'with complex model data' do
      let(:complex_model) do
        {
          'id' => 999,
          'object_type' => 'device',
          'name' => 'Test Device',
          'user_id' => 456,
          'archivedobject_id' => 789,
          'custom_field' => 'custom_value'
        }
      end
      let(:service_instance) { instance_double(Karafka::Itam::EntityDestroyService) }

      before do
        allow(Karafka::Itam::SyncServiceFactory).to receive(:build)
          .and_return(service_instance)
        allow(service_instance).to receive(:call).and_return(:completed)
      end

      it 'passes the entire model to the factory' do
        service = described_class.new(event: event, model: complex_model)
        service.call
        expect(Karafka::Itam::SyncServiceFactory).to have_received(:build)
          .with(event: event, model: complex_model)
      end
    end
  end

  describe 'inheritance' do
    it 'inherits from ApplicationService' do
      expect(described_class.superclass).to eq(ApplicationService)
    end

    it 'can be called using class method' do
      event = 'd42_device_destroy'
      model = { 'id' => 123, 'object_type' => 'device' }
      service_instance = instance_double(Karafka::Itam::EntityDestroyService)

      allow(Karafka::Itam::SyncServiceFactory).to receive(:build)
        .and_return(service_instance)
      allow(service_instance).to receive(:call).and_return(:done)

      result = described_class.call(event: event, model: model)
      expect(result).to eq(:done)
    end
  end

  describe 'attribute accessors' do
    let(:event) { 'd42_device_destroy' }
    let(:model) { { 'id' => 123, 'object_type' => 'device' } }
    let(:service) { described_class.new(event: event, model: model) }

    it 'provides read access to event' do
      expect(service.event).to eq(event)
    end

    it 'provides read access to model' do
      expect(service.model).to eq(model)
    end

    it 'provides read access to entity_name' do
      expect(service.entity_name).to eq('device')
    end

    it 'provides write access to entity_name' do
      service.entity_name = 'asset'
      expect(service.entity_name).to eq('asset')
    end
  end

  describe 'edge cases' do
    context 'with empty model' do
      let(:event) { 'd42_device_destroy' }
      let(:model) { {} }
      let(:service_instance) { instance_double(Karafka::Itam::EntityDestroyService) }

      before do
        allow(Karafka::Itam::SyncServiceFactory).to receive(:build)
          .and_return(service_instance)
        allow(service_instance).to receive(:call).and_return(nil)
      end

      it 'handles empty model gracefully' do
        service = described_class.new(event: event, model: model)
        expect(service.entity_name).to be_nil
        expect { service.call }.not_to raise_error
      end
    end

    context 'with symbolized keys in model' do
      let(:event) { 'd42_device_destroy' }
      let(:model) { { 'id' => 123, 'object_type' => 'device' } }
      let(:service_instance) { instance_double(Karafka::Itam::EntityDestroyService) }

      before do
        allow(Karafka::Itam::SyncServiceFactory).to receive(:build)
          .and_return(service_instance)
        allow(service_instance).to receive(:call).and_return(nil)
      end

      it 'works with string keys in model' do
        service = described_class.new(event: event, model: model)
        expect(service.entity_name).to eq('device')
        expect { service.call }.not_to raise_error
      end
    end
  end
end

# frozen_string_literal: true

require 'rails_helper'
require 'karafka/itam/sync_service_factory'

RSpec.describe Karafka::Itam::SyncServiceFactory, type: :service do
  describe '.build' do
    let(:model) { { 'id' => 123, 'object_type' => 'device' } }

    describe 'event pattern matching' do
      context 'when event matches _archive_destroy pattern' do
        let(:event) { 'd42_device_archive_destroy' }

        it 'returns ArchiveEntityDestroyService instance' do
          service = described_class.build(event: event, model: model)
          expect(service).to be_an_instance_of(Karafka::Itam::ArchiveEntityDestroyService)
        end

        it 'initializes service with correct parameters' do
          service = described_class.build(event: event, model: model)
          expect(service.event).to eq(event)
          expect(service.model).to eq(model)
        end
      end

      context 'when event matches _archive pattern (but not _archive_destroy)' do
        let(:event) { 'd42_device_archive' }

        it 'returns EntityArchiveService instance' do
          service = described_class.build(event: event, model: model)
          expect(service).to be_an_instance_of(Karafka::Itam::EntityArchiveService)
        end

        it 'initializes service with correct parameters' do
          service = described_class.build(event: event, model: model)
          expect(service.event).to eq(event)
          expect(service.model).to eq(model)
        end
      end

      context 'when event matches _destroy pattern' do
        let(:event) { 'd42_device_destroy' }

        it 'returns EntityDestroyService instance' do
          service = described_class.build(event: event, model: model)
          expect(service).to be_an_instance_of(Karafka::Itam::EntityDestroyService)
        end

        it 'initializes service with correct parameters' do
          service = described_class.build(event: event, model: model)
          expect(service.event).to eq(event)
          expect(service.model).to eq(model)
        end
      end

      context 'when event matches _update pattern' do
        let(:event) { 'd42_device_update' }

        it 'returns EntityUpdateService instance' do
          service = described_class.build(event: event, model: model)
          expect(service).to be_an_instance_of(Karafka::Itam::EntityUpdateService)
        end

        it 'initializes service with correct parameters' do
          service = described_class.build(event: event, model: model)
          expect(service.event).to eq(event)
          expect(service.model).to eq(model)
        end
      end
    end

    describe 'multiple entity types' do
      shared_examples 'handles destroy events correctly' do |entity_type|
        let(:event) { "d42_#{entity_type}_destroy" }
        let(:model) { { 'id' => 123, 'object_type' => entity_type } }

        it "returns EntityDestroyService for #{entity_type}" do
          service = described_class.build(event: event, model: model)
          expect(service).to be_an_instance_of(Karafka::Itam::EntityDestroyService)
        end
      end

      %w[device asset resource businessservice part].each do |entity_type|
        include_examples 'handles destroy events correctly', entity_type
      end
    end

    describe 'pattern matching priority' do
      context 'when event could match multiple patterns' do
        let(:event) { 'd42_resource_archive_destroy' }

        it 'matches _archive_destroy before _archive' do
          service = described_class.build(event: event, model: model)
          expect(service).to be_an_instance_of(Karafka::Itam::ArchiveEntityDestroyService)
          expect(service).not_to be_an_instance_of(Karafka::Itam::EntityArchiveService)
        end

        it 'matches _archive_destroy before _destroy' do
          service = described_class.build(event: event, model: model)
          expect(service).to be_an_instance_of(Karafka::Itam::ArchiveEntityDestroyService)
          expect(service).not_to be_an_instance_of(Karafka::Itam::EntityDestroyService)
        end
      end
    end

    describe 'error handling' do
      context 'when event type is unknown' do
        let(:event) { 'd42_device_unknown_operation' }

        it 'raises an error with descriptive message' do
          expect { described_class.build(event: event, model: model) }.to raise_error(
            RuntimeError,
            /Unknown event type: #{event}/
          )
        end

        it 'includes expected event types in error message' do
          expect { described_class.build(event: event, model: model) }.to raise_error(
            /Expected one of: .*d42_device_destroy/
          )
        end
      end

      context 'when event is nil' do
        let(:event) { nil }

        it 'raises an error' do
          expect { described_class.build(event: event, model: model) }.to raise_error(RuntimeError)
        end
      end

      context 'when event is empty string' do
        let(:event) { '' }

        it 'raises an error' do
          expect { described_class.build(event: event, model: model) }.to raise_error(RuntimeError)
        end
      end
    end

    describe 'edge cases' do
      context 'with different model structures' do
        let(:event) { 'd42_device_destroy' }

        it 'handles model with archivedobject_id' do
          model_with_archive = { 'id' => 123, 'object_type' => 'device', 'archivedobject_id' => 456 }
          service = described_class.build(event: event, model: model_with_archive)
          expect(service).to be_an_instance_of(Karafka::Itam::EntityDestroyService)
          expect(service.model).to eq(model_with_archive)
        end

        it 'handles model with additional attributes' do
          rich_model = { 'id' => 123, 'object_type' => 'device', 'name' => 'Test Device', 'user_id' => 789 }
          service = described_class.build(event: event, model: rich_model)
          expect(service).to be_an_instance_of(Karafka::Itam::EntityDestroyService)
          expect(service.model).to eq(rich_model)
        end
      end

      context 'with case sensitivity' do
        let(:event) { 'd42_device_DESTROY' }

        it 'is case sensitive for event matching' do
          expect { described_class.build(event: event, model: model) }.to raise_error(RuntimeError)
        end
      end

      context 'with archive events for different entity types' do
        it 'handles device archive' do
          event = 'd42_device_archive'
          service = described_class.build(event: event, model: model)
          expect(service).to be_an_instance_of(Karafka::Itam::EntityArchiveService)
        end

        it 'handles resource archive' do
          event = 'd42_resource_archive'
          model_with_resource = model.merge('object_type' => 'resource')
          service = described_class.build(event: event, model: model_with_resource)
          expect(service).to be_an_instance_of(Karafka::Itam::EntityArchiveService)
        end
      end
    end

    describe '.determine_service_class (private method)' do
      it 'returns correct service class for each pattern' do
        aggregate_failures do
          expect(described_class.send(:determine_service_class, 'd42_device_archive_destroy'))
            .to eq(Karafka::Itam::ArchiveEntityDestroyService)
          
          expect(described_class.send(:determine_service_class, 'd42_device_archive'))
            .to eq(Karafka::Itam::EntityArchiveService)
          
          expect(described_class.send(:determine_service_class, 'd42_device_destroy'))
            .to eq(Karafka::Itam::EntityDestroyService)
          
          expect(described_class.send(:determine_service_class, 'd42_device_update'))
            .to eq(Karafka::Itam::EntityUpdateService)
        end
      end

      it 'returns nil for unknown event types' do
        result = described_class.send(:determine_service_class, 'unknown_event_type')
        expect(result).to be_nil
      end
    end

    describe 'EVENT_PATTERN_TO_SERVICE constant' do
      it 'is frozen' do
        expect(described_class::EVENT_PATTERN_TO_SERVICE).to be_frozen
      end

      it 'contains correct number of patterns' do
        expect(described_class::EVENT_PATTERN_TO_SERVICE.size).to eq(4)
      end

      it 'patterns are in correct priority order' do
        patterns = described_class::EVENT_PATTERN_TO_SERVICE.map(&:first)
        expect(patterns[0].source).to include('archive_destroy')
        expect(patterns[1].source).to include('archive')
        expect(patterns[2].source).to include('destroy')
        expect(patterns[3].source).to include('update')
      end
    end
  end
end

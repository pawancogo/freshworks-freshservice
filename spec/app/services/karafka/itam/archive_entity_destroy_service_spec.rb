# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Karafka::Itam::ArchiveEntityDestroyService, type: :service do
  let(:event) { 'd42_device_archive_destroy' }
  let(:model) { { 'id' => 123, 'object_type' => 'device', 'archivedobject_id' => 456 } }
  let(:service) { described_class.new(event: event, model: model) }

  describe 'constants' do
    it 'defines SUPPORTED_ENTITIES' do
      expect(described_class::SUPPORTED_ENTITIES).to contain_exactly('device', 'resource')
    end

    it 'only supports device and resource for archived entity destruction' do
      expect(described_class::SUPPORTED_ENTITIES).not_to include('asset')
      expect(described_class::SUPPORTED_ENTITIES).not_to include('businessservice')
      expect(described_class::SUPPORTED_ENTITIES).not_to include('part')
    end
  end

  describe 'module inclusion' do
    it 'includes AssociationsHelper' do
      expect(described_class.included_modules).to include(Karafka::Itam::AssociationsHelper)
    end
  end

  describe 'inheritance' do
    it 'inherits from SyncService' do
      expect(described_class.superclass).to eq(Karafka::Itam::SyncService)
    end
  end

  describe '#call' do
    context 'when entity is not in SUPPORTED_ENTITIES' do
      let(:model) { { 'id' => 123, 'object_type' => 'asset', 'archivedobject_id' => 456 } }

      it 'returns nil without processing' do
        expect(service).not_to receive(:enqueue_destroy_worker)
        result = service.call
        expect(result).to be_nil
      end

      it 'does not check for associations' do
        expect(service).not_to receive(:check_for_archived_associations)
        service.call
      end
    end

    context 'when entity is device (supported)' do
      let(:model) { { 'id' => 123, 'object_type' => 'device', 'archivedobject_id' => 456 } }

      context 'when archived associations exist' do
        before do
          allow(service).to receive(:check_for_archived_associations)
            .with(entity_name: 'device', model: model, archived: true)
            .and_return(true)
          allow(SidekiqWorker).to receive(:enqueue)
        end

        it 'enqueues destroy worker' do
          service.call
          expect(SidekiqWorker).to have_received(:enqueue).with(
            ::Itam::AssociationDestroyWorker,
            {
              item_id: 123,
              item_type: 'device',
              archived: true,
              archived_obj_id: 456
            }
          )
        end

        it 'passes all required parameters including archived flag' do
          service.call
          expect(SidekiqWorker).to have_received(:enqueue).with(
            ::Itam::AssociationDestroyWorker,
            hash_including(
              item_id: 123,
              item_type: 'device',
              archived: true,
              archived_obj_id: 456
            )
          )
        end
      end

      context 'when no archived associations exist' do
        before do
          allow(service).to receive(:check_for_archived_associations)
            .with(entity_name: 'device', model: model, archived: true)
            .and_return(false)
          allow(SidekiqWorker).to receive(:enqueue)
        end

        it 'does not enqueue destroy worker' do
          service.call
          expect(SidekiqWorker).not_to have_received(:enqueue)
        end
      end
    end

    context 'when entity is resource (supported)' do
      let(:model) { { 'id' => 789, 'object_type' => 'resource', 'archivedobject_id' => 999 } }

      context 'when archived associations exist' do
        before do
          allow(service).to receive(:check_for_archived_associations)
            .with(entity_name: 'resource', model: model, archived: true)
            .and_return(true)
          allow(SidekiqWorker).to receive(:enqueue)
        end

        it 'enqueues destroy worker with resource type' do
          service.call
          expect(SidekiqWorker).to have_received(:enqueue).with(
            ::Itam::AssociationDestroyWorker,
            {
              item_id: 789,
              item_type: 'resource',
              archived: true,
              archived_obj_id: 999
            }
          )
        end
      end

      context 'when no archived associations exist' do
        before do
          allow(service).to receive(:check_for_archived_associations)
            .with(entity_name: 'resource', model: model, archived: true)
            .and_return(false)
          allow(SidekiqWorker).to receive(:enqueue)
        end

        it 'does not enqueue destroy worker' do
          service.call
          expect(SidekiqWorker).not_to have_received(:enqueue)
        end
      end
    end

    context 'when entity is businessservice (not supported)' do
      let(:model) { { 'id' => 111, 'object_type' => 'businessservice', 'archivedobject_id' => 222 } }

      before do
        allow(SidekiqWorker).to receive(:enqueue)
      end

      it 'does not process the destroy' do
        service.call
        expect(SidekiqWorker).not_to have_received(:enqueue)
      end

      it 'does not check associations' do
        expect(service).not_to receive(:check_for_archived_associations)
        service.call
      end
    end

    context 'when entity is part (not supported)' do
      let(:model) { { 'id' => 333, 'object_type' => 'part', 'archivedobject_id' => 444 } }

      before do
        allow(SidekiqWorker).to receive(:enqueue)
      end

      it 'does not process the destroy' do
        service.call
        expect(SidekiqWorker).not_to have_received(:enqueue)
      end
    end

    context 'when entity is asset (not supported)' do
      let(:model) { { 'id' => 555, 'object_type' => 'asset', 'archivedobject_id' => 666 } }

      before do
        allow(SidekiqWorker).to receive(:enqueue)
      end

      it 'does not process the destroy' do
        service.call
        expect(SidekiqWorker).not_to have_received(:enqueue)
      end
    end
  end

  describe '#enqueue_destroy_worker (private)' do
    before do
      allow(SidekiqWorker).to receive(:enqueue)
    end

    it 'enqueues AssociationDestroyWorker with correct parameters' do
      service.send(:enqueue_destroy_worker)
      expect(SidekiqWorker).to have_received(:enqueue).with(
        ::Itam::AssociationDestroyWorker,
        {
          item_id: 123,
          item_type: 'device',
          archived: true,
          archived_obj_id: 456
        }
      )
    end

    it 'always sets archived flag to true' do
      service.send(:enqueue_destroy_worker)
      expect(SidekiqWorker).to have_received(:enqueue).with(
        ::Itam::AssociationDestroyWorker,
        hash_including(archived: true)
      )
    end

    context 'with different model data' do
      let(:model) { { 'id' => 999, 'object_type' => 'resource', 'archivedobject_id' => 888 } }

      it 'extracts correct values from model' do
        service.send(:enqueue_destroy_worker)
        expect(SidekiqWorker).to have_received(:enqueue).with(
          ::Itam::AssociationDestroyWorker,
          {
            item_id: 999,
            item_type: 'resource',
            archived: true,
            archived_obj_id: 888
          }
        )
      end
    end

    context 'when entity_name is dynamically changed' do
      before do
        service.entity_name = 'custom_entity'
      end

      it 'uses the current entity_name' do
        service.send(:enqueue_destroy_worker)
        expect(SidekiqWorker).to have_received(:enqueue).with(
          ::Itam::AssociationDestroyWorker,
          hash_including(item_type: 'custom_entity')
        )
      end
    end
  end

  describe 'integration with AssociationsHelper' do
    let(:model) { { 'id' => 123, 'object_type' => 'device', 'archivedobject_id' => 456 } }

    context 'when checking archived associations' do
      before do
        allow(service).to receive(:association_exists?)
          .with(:tpcr, :archived, entity_name: 'device', model: model, archived: true)
          .and_return(true)
        allow(service).to receive(:association_exists?)
          .with(:po, :archived, entity_name: 'device', model: model, archived: true)
          .and_return(false)
        allow(service).to receive(:association_exists?)
          .with(:contract, :archived, entity_name: 'device', model: model, archived: true)
          .and_return(false)
        allow(SidekiqWorker).to receive(:enqueue)
      end

      it 'checks for archived associations (not active)' do
        expect(service).to receive(:check_for_archived_associations)
          .with(entity_name: 'device', model: model, archived: true)
          .and_call_original
        service.call
      end

      it 'enqueues worker when at least one archived association exists' do
        service.call
        expect(SidekiqWorker).to have_received(:enqueue).with(
          ::Itam::AssociationDestroyWorker,
          {
            item_id: 123,
            item_type: 'device',
            archived: true,
            archived_obj_id: 456
          }
        )
      end
    end

    context 'when no archived associations exist' do
      before do
        allow(service).to receive(:association_exists?).and_return(false)
        allow(SidekiqWorker).to receive(:enqueue)
      end

      it 'does not enqueue worker' do
        service.call
        expect(SidekiqWorker).not_to have_received(:enqueue)
      end
    end
  end

  describe 'edge cases' do
    context 'when archivedobject_id is nil' do
      let(:model) { { 'id' => 123, 'object_type' => 'device', 'archivedobject_id' => nil } }

      before do
        allow(service).to receive(:check_for_archived_associations).and_return(true)
        allow(SidekiqWorker).to receive(:enqueue)
      end

      it 'still enqueues worker with nil archived_obj_id' do
        service.call
        expect(SidekiqWorker).to have_received(:enqueue).with(
          ::Itam::AssociationDestroyWorker,
          {
            item_id: 123,
            item_type: 'device',
            archived: true,
            archived_obj_id: nil
          }
        )
      end
    end

    context 'when archivedobject_id is missing from model' do
      let(:model) { { 'id' => 123, 'object_type' => 'device' } }

      before do
        allow(service).to receive(:check_for_archived_associations).and_return(true)
        allow(SidekiqWorker).to receive(:enqueue)
      end

      it 'enqueues worker with nil archived_obj_id' do
        service.call
        expect(SidekiqWorker).to have_received(:enqueue).with(
          ::Itam::AssociationDestroyWorker,
          {
            item_id: 123,
            item_type: 'device',
            archived: true,
            archived_obj_id: nil
          }
        )
      end
    end

    context 'when id is nil' do
      let(:model) { { 'id' => nil, 'object_type' => 'device', 'archivedobject_id' => 456 } }

      before do
        allow(service).to receive(:check_for_archived_associations).and_return(true)
        allow(SidekiqWorker).to receive(:enqueue)
      end

      it 'still enqueues worker with nil item_id' do
        service.call
        expect(SidekiqWorker).to have_received(:enqueue).with(
          ::Itam::AssociationDestroyWorker,
          {
            item_id: nil,
            item_type: 'device',
            archived: true,
            archived_obj_id: 456
          }
        )
      end
    end

    context 'when model has additional attributes' do
      let(:model) do
        {
          'id' => 123,
          'object_type' => 'device',
          'archivedobject_id' => 456,
          'name' => 'Test Device',
          'user_id' => 789,
          'custom_field' => 'value'
        }
      end

      before do
        allow(service).to receive(:check_for_archived_associations).and_return(true)
        allow(SidekiqWorker).to receive(:enqueue)
      end

      it 'extracts only required fields for worker' do
        service.call
        expect(SidekiqWorker).to have_received(:enqueue).with(
          ::Itam::AssociationDestroyWorker,
          {
            item_id: 123,
            item_type: 'device',
            archived: true,
            archived_obj_id: 456
          }
        )
      end
    end
  end

  describe 'complete workflow scenarios' do
    context 'archived device destroy with archived tpcr associations' do
      let(:model) { { 'id' => 123, 'object_type' => 'device', 'archivedobject_id' => 456 } }

      before do
        allow(service).to receive(:check_for_archived_associations)
          .with(entity_name: 'device', model: model, archived: true)
          .and_return(true)
        allow(SidekiqWorker).to receive(:enqueue)
      end

      it 'processes complete archived entity destroy workflow' do
        service.call
        expect(SidekiqWorker).to have_received(:enqueue).once
      end
    end

    context 'archived resource destroy with archived contract associations' do
      let(:model) { { 'id' => 789, 'object_type' => 'resource', 'archivedobject_id' => 999 } }

      before do
        allow(service).to receive(:check_for_archived_associations)
          .with(entity_name: 'resource', model: model, archived: true)
          .and_return(true)
        allow(SidekiqWorker).to receive(:enqueue)
      end

      it 'processes complete archived entity destroy workflow for resource' do
        service.call
        expect(SidekiqWorker).to have_received(:enqueue).once.with(
          ::Itam::AssociationDestroyWorker,
          {
            item_id: 789,
            item_type: 'resource',
            archived: true,
            archived_obj_id: 999
          }
        )
      end
    end

    context 'archived device destroy with no archived associations' do
      let(:model) { { 'id' => 123, 'object_type' => 'device', 'archivedobject_id' => 456 } }

      before do
        allow(service).to receive(:check_for_archived_associations)
          .with(entity_name: 'device', model: model, archived: true)
          .and_return(false)
        allow(SidekiqWorker).to receive(:enqueue)
      end

      it 'does not enqueue worker when no archived associations exist' do
        service.call
        expect(SidekiqWorker).not_to have_received(:enqueue)
      end
    end
  end

  describe 'comparison with other services' do
    it 'supports same entity types as EntityArchiveService' do
      expect(described_class::SUPPORTED_ENTITIES).to match_array(
        Karafka::Itam::EntityArchiveService::SUPPORTED_ENTITIES
      )
    end

    it 'supports fewer entity types than EntityDestroyService' do
      expect(described_class::SUPPORTED_ENTITIES.size).to be < 
        Karafka::Itam::EntityDestroyService::SUPPORTED_ENTITIES.size
    end

    it 'does not have ENTITY_OVERRIDES unlike EntityDestroyService' do
      expect(described_class.constants).not_to include(:ENTITY_OVERRIDES)
    end
  end

  describe 'archived vs active associations differentiation' do
    let(:model) { { 'id' => 123, 'object_type' => 'device', 'archivedobject_id' => 456 } }

    it 'checks for archived associations, not active ones' do
      expect(service).to receive(:check_for_archived_associations)
        .with(entity_name: 'device', model: model, archived: true)
        .and_return(false)
      expect(service).not_to receive(:check_for_active_associations)
      service.call
    end

    it 'passes archived: true flag to check_for_archived_associations' do
      allow(SidekiqWorker).to receive(:enqueue)
      expect(service).to receive(:check_for_archived_associations)
        .with(hash_including(archived: true))
        .and_return(true)
      service.call
    end
  end
end

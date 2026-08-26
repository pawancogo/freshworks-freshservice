# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Karafka::Itam::EntityDestroyService, type: :service do
  let(:event) { 'd42_device_destroy' }
  let(:model) { { 'id' => 123, 'object_type' => 'device' } }
  let(:service) { described_class.new(event: event, model: model) }

  describe 'constants' do
    it 'defines SUPPORTED_ENTITIES' do
      expect(described_class::SUPPORTED_ENTITIES).to contain_exactly(
        'device', 'asset', 'resource', 'businessservice', 'part'
      )
    end

    it 'defines ENTITY_OVERRIDES' do
      expect(described_class::ENTITY_OVERRIDES).to be_a(Hash)
      expect(described_class::ENTITY_OVERRIDES).to have_key('businessservice')
      expect(described_class::ENTITY_OVERRIDES).to have_key('part')
    end

    it 'configures businessservice with type override and only_usecase' do
      config = described_class::ENTITY_OVERRIDES['businessservice']
      expect(config[:type]).to eq('business_service')
      expect(config[:only_usecase]).to eq(:tpcr)
    end

    it 'configures part with only_usecase' do
      config = described_class::ENTITY_OVERRIDES['part']
      expect(config[:only_usecase]).to eq(:po)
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
      let(:model) { { 'id' => 123, 'object_type' => 'unsupported' } }

      it 'returns nil without processing' do
        expect(service).not_to receive(:enqueue_destroy_worker)
        result = service.call
        expect(result).to be_nil
      end

      it 'does not check for associations' do
        expect(service).not_to receive(:should_destroy?)
        service.call
      end
    end

    context 'when entity is device (no overrides)' do
      let(:model) { { 'id' => 123, 'object_type' => 'device' } }

      context 'when associations exist' do
        before do
          allow(service).to receive(:check_for_active_associations)
            .with(entity_name: 'device', model: model)
            .and_return(true)
          allow(SidekiqWorker).to receive(:enqueue)
        end

        it 'enqueues destroy worker' do
          service.call
          expect(SidekiqWorker).to have_received(:enqueue).with(
            ::Itam::AssociationDestroyWorker,
            { item_id: 123, item_type: 'device' }
          )
        end

        it 'uses device as entity type without override' do
          service.call
          expect(SidekiqWorker).to have_received(:enqueue).with(
            ::Itam::AssociationDestroyWorker,
            hash_including(item_type: 'device')
          )
        end
      end

      context 'when no associations exist' do
        before do
          allow(service).to receive(:check_for_active_associations)
            .with(entity_name: 'device', model: model)
            .and_return(false)
          allow(SidekiqWorker).to receive(:enqueue)
        end

        it 'does not enqueue destroy worker' do
          service.call
          expect(SidekiqWorker).not_to have_received(:enqueue)
        end
      end
    end

    context 'when entity is asset (no overrides)' do
      let(:model) { { 'id' => 456, 'object_type' => 'asset' } }

      before do
        allow(service).to receive(:check_for_active_associations)
          .with(entity_name: 'asset', model: model)
          .and_return(true)
        allow(SidekiqWorker).to receive(:enqueue)
      end

      it 'enqueues destroy worker with asset type' do
        service.call
        expect(SidekiqWorker).to have_received(:enqueue).with(
          ::Itam::AssociationDestroyWorker,
          { item_id: 456, item_type: 'asset' }
        )
      end
    end

    context 'when entity is resource (no overrides)' do
      let(:model) { { 'id' => 789, 'object_type' => 'resource' } }

      before do
        allow(service).to receive(:check_for_active_associations)
          .with(entity_name: 'resource', model: model)
          .and_return(true)
        allow(SidekiqWorker).to receive(:enqueue)
      end

      it 'enqueues destroy worker with resource type' do
        service.call
        expect(SidekiqWorker).to have_received(:enqueue).with(
          ::Itam::AssociationDestroyWorker,
          { item_id: 789, item_type: 'resource' }
        )
      end
    end

    context 'when entity is businessservice (with type override)' do
      let(:model) { { 'id' => 999, 'object_type' => 'businessservice' } }

      context 'when tpcr association exists' do
        before do
          allow(service).to receive(:association_exists?)
            .with(:tpcr, :active, entity_name: 'business_service', model: model)
            .and_return(true)
          allow(SidekiqWorker).to receive(:enqueue)
        end

        it 'enqueues destroy worker with business_service type override' do
          service.call
          expect(SidekiqWorker).to have_received(:enqueue).with(
            ::Itam::AssociationDestroyWorker,
            { item_id: 999, item_type: 'business_service' }
          )
        end

        it 'checks only tpcr association (only_usecase)' do
          expect(service).to receive(:association_exists?)
            .with(:tpcr, :active, entity_name: 'business_service', model: model)
            .and_return(true)
          service.call
        end
      end

      context 'when tpcr association does not exist' do
        before do
          allow(service).to receive(:association_exists?)
            .with(:tpcr, :active, entity_name: 'business_service', model: model)
            .and_return(false)
          allow(SidekiqWorker).to receive(:enqueue)
        end

        it 'does not enqueue destroy worker' do
          service.call
          expect(SidekiqWorker).not_to have_received(:enqueue)
        end
      end
    end

    context 'when entity is part (with only_usecase override)' do
      let(:model) { { 'id' => 555, 'object_type' => 'part' } }

      context 'when po association exists' do
        before do
          allow(service).to receive(:association_exists?)
            .with(:po, :active, entity_name: 'part', model: model)
            .and_return(true)
          allow(SidekiqWorker).to receive(:enqueue)
        end

        it 'enqueues destroy worker with part type (no type override)' do
          service.call
          expect(SidekiqWorker).to have_received(:enqueue).with(
            ::Itam::AssociationDestroyWorker,
            { item_id: 555, item_type: 'part' }
          )
        end

        it 'checks only po association (only_usecase)' do
          expect(service).to receive(:association_exists?)
            .with(:po, :active, entity_name: 'part', model: model)
            .and_return(true)
          service.call
        end
      end

      context 'when po association does not exist' do
        before do
          allow(service).to receive(:association_exists?)
            .with(:po, :active, entity_name: 'part', model: model)
            .and_return(false)
          allow(SidekiqWorker).to receive(:enqueue)
        end

        it 'does not enqueue destroy worker' do
          service.call
          expect(SidekiqWorker).not_to have_received(:enqueue)
        end
      end
    end
  end

  describe '#should_destroy? (private)' do
    context 'for entity without override' do
      it 'checks all active associations for device' do
        expect(service).to receive(:check_for_active_associations)
          .with(entity_name: 'device', model: model)
          .and_return(true)
        result = service.send(:should_destroy?, 'device')
        expect(result).to be true
      end

      it 'checks all active associations for asset' do
        model = { 'id' => 456, 'object_type' => 'asset' }
        service = described_class.new(event: event, model: model)
        expect(service).to receive(:check_for_active_associations)
          .with(entity_name: 'asset', model: model)
          .and_return(false)
        result = service.send(:should_destroy?, 'asset')
        expect(result).to be false
      end
    end

    context 'for entity with only_usecase override' do
      it 'checks only specific association for businessservice' do
        model = { 'id' => 999, 'object_type' => 'businessservice' }
        service = described_class.new(event: event, model: model)
        expect(service).to receive(:association_exists?)
          .with(:tpcr, :active, entity_name: 'business_service', model: model)
          .and_return(true)
        result = service.send(:should_destroy?, 'businessservice')
        expect(result).to be true
      end

      it 'checks only specific association for part' do
        model = { 'id' => 555, 'object_type' => 'part' }
        service = described_class.new(event: event, model: model)
        expect(service).to receive(:association_exists?)
          .with(:po, :active, entity_name: 'part', model: model)
          .and_return(false)
        result = service.send(:should_destroy?, 'part')
        expect(result).to be false
      end
    end

    context 'when override has only_usecase but not type' do
      it 'still checks the specific association' do
        model = { 'id' => 555, 'object_type' => 'part' }
        service = described_class.new(event: event, model: model)
        expect(service).not_to receive(:check_for_active_associations)
        expect(service).to receive(:association_exists?)
          .with(:po, :active, entity_name: 'part', model: model)
          .and_return(true)
        service.send(:should_destroy?, 'part')
      end
    end
  end

  describe '#enqueue_destroy_worker (private)' do
    before do
      allow(SidekiqWorker).to receive(:enqueue)
    end

    it 'enqueues AssociationDestroyWorker with correct parameters' do
      service.send(:enqueue_destroy_worker, 'device')
      expect(SidekiqWorker).to have_received(:enqueue).with(
        ::Itam::AssociationDestroyWorker,
        { item_id: 123, item_type: 'device' }
      )
    end

    it 'uses item_id from model' do
      model = { 'id' => 999, 'object_type' => 'asset' }
      service = described_class.new(event: event, model: model)
      service.send(:enqueue_destroy_worker, 'asset')
      expect(SidekiqWorker).to have_received(:enqueue).with(
        ::Itam::AssociationDestroyWorker,
        { item_id: 999, item_type: 'asset' }
      )
    end

    it 'uses provided entity_type parameter' do
      service.send(:enqueue_destroy_worker, 'business_service')
      expect(SidekiqWorker).to have_received(:enqueue).with(
        ::Itam::AssociationDestroyWorker,
        { item_id: 123, item_type: 'business_service' }
      )
    end
  end

  describe 'integration with AssociationsHelper' do
    let(:model) { { 'id' => 123, 'object_type' => 'device' } }

    context 'when multiple association types exist' do
      before do
        allow(service).to receive(:association_exists?)
          .with(:tpcr, :active, entity_name: 'device', model: model, archived: false)
          .and_return(true)
        allow(service).to receive(:association_exists?)
          .with(:po, :active, entity_name: 'device', model: model, archived: false)
          .and_return(false)
        allow(service).to receive(:association_exists?)
          .with(:contract, :active, entity_name: 'device', model: model, archived: false)
          .and_return(true)
        allow(SidekiqWorker).to receive(:enqueue)
      end

      it 'enqueues worker when at least one association exists' do
        service.call
        expect(SidekiqWorker).to have_received(:enqueue).with(
          ::Itam::AssociationDestroyWorker,
          { item_id: 123, item_type: 'device' }
        )
      end
    end
  end

  describe 'edge cases' do
    context 'when model id is nil' do
      let(:model) { { 'id' => nil, 'object_type' => 'device' } }

      before do
        allow(service).to receive(:check_for_active_associations).and_return(true)
        allow(SidekiqWorker).to receive(:enqueue)
      end

      it 'still enqueues worker with nil id' do
        service.call
        expect(SidekiqWorker).to have_received(:enqueue).with(
          ::Itam::AssociationDestroyWorker,
          { item_id: nil, item_type: 'device' }
        )
      end
    end

    context 'when entity_name changes dynamically' do
      before do
        allow(service).to receive(:check_for_active_associations).and_return(true)
        allow(SidekiqWorker).to receive(:enqueue)
      end

      it 'uses current entity_name value' do
        service.entity_name = 'asset'
        service.call
        expect(SidekiqWorker).to have_received(:enqueue).with(
          ::Itam::AssociationDestroyWorker,
          { item_id: 123, item_type: 'asset' }
        )
      end
    end

    context 'when model has archivedobject_id' do
      let(:model) { { 'id' => 123, 'object_type' => 'device', 'archivedobject_id' => 456 } }

      before do
        allow(service).to receive(:check_for_active_associations)
          .with(entity_name: 'device', model: model)
          .and_return(true)
        allow(SidekiqWorker).to receive(:enqueue)
      end

      it 'uses id (not archivedobject_id) for destroy operations' do
        service.call
        expect(SidekiqWorker).to have_received(:enqueue).with(
          ::Itam::AssociationDestroyWorker,
          { item_id: 123, item_type: 'device' }
        )
      end
    end
  end

  describe 'complete workflow scenarios' do
    context 'device destroy with tpcr and contract associations' do
      let(:model) { { 'id' => 123, 'object_type' => 'device' } }

      before do
        allow(service).to receive(:check_for_active_associations)
          .with(entity_name: 'device', model: model)
          .and_return(true)
        allow(SidekiqWorker).to receive(:enqueue)
      end

      it 'processes complete destroy workflow' do
        service.call
        expect(SidekiqWorker).to have_received(:enqueue).once
      end
    end

    context 'businessservice destroy with type override' do
      let(:model) { { 'id' => 999, 'object_type' => 'businessservice' } }
      let(:service) { described_class.new(event: 'd42_businessservice_destroy', model: model) }

      before do
        allow(service).to receive(:association_exists?)
          .with(:tpcr, :active, entity_name: 'business_service', model: model)
          .and_return(true)
        allow(SidekiqWorker).to receive(:enqueue)
      end

      it 'applies type override in complete workflow' do
        service.call
        expect(SidekiqWorker).to have_received(:enqueue).with(
          ::Itam::AssociationDestroyWorker,
          { item_id: 999, item_type: 'business_service' }
        )
      end
    end
  end
end

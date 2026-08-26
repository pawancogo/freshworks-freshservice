# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Channel::AssociationsCheckService, type: :service do
  let(:account) { @account }
  let(:type) { Itam::Constants::ENTITY_TYPES[:vendor] }
  let(:type_id) { 123 }
  let(:service) { described_class.new(type: type, type_id: type_id) }

  before do
    allow(Account).to receive(:current).and_return(account)
  end

  describe '#initialize' do
    it 'converts type to integer' do
      service = described_class.new(type: '1', type_id: type_id)
      expect(service.instance_variable_get(:@type)).to eq(1)
    end

    it 'converts single type_id to array' do
      service = described_class.new(type: type, type_id: 123)
      expect(service.instance_variable_get(:@type_ids)).to eq([123])
    end

    it 'keeps array type_id as array' do
      service = described_class.new(type: type, type_id: [123, 456])
      expect(service.instance_variable_get(:@type_ids)).to eq([123, 456])
    end

    it 'converts string type_id to integer array' do
      service = described_class.new(type: type, type_id: %w[123 456])
      expect(service.instance_variable_get(:@type_ids)).to eq([123, 456])
    end
  end

  describe '#call' do
    context 'when type is vendor' do
      let(:type) { Itam::Constants::ENTITY_TYPES[:vendor] }

      it 'calls check_vendor_associations' do
        expect(service).to receive(:check_vendor_associations)
        service.call
      end

      it 'returns vendor associations count' do
        allow(Pom::PurchaseOrder).to receive_message_chain(:where, :count).and_return(3)
        allow(Cmdb::Contract).to receive_message_chain(:where, :count).and_return(2)

        result = service.call

        expect(result).to eq({
          purchase_orders: 3,
          contracts: 2,
          service_items: 0
        })
      end

      context 'with multiple vendor IDs' do
        let(:type_id) { [123, 456] }

        it 'queries for all vendor IDs' do
          purchase_orders_relation = double('PurchaseOrderRelation')
          contracts_relation = double('ContractRelation')

          expect(Pom::PurchaseOrder).to receive(:where).with(d42_vendor_id: [123, 456]).and_return(purchase_orders_relation)
          expect(purchase_orders_relation).to receive(:count).and_return(5)
          expect(Cmdb::Contract).to receive(:where).with(d42_vendor_id: [123, 456]).and_return(contracts_relation)
          expect(contracts_relation).to receive(:count).and_return(3)

          result = service.call

          expect(result[:purchase_orders]).to eq(5)
          expect(result[:contracts]).to eq(3)
        end
      end
    end

    context 'when type is software_component' do
      let(:type) { Itam::Constants::ENTITY_TYPES[:software_component] }

      it 'calls check_software_component_associations' do
        expect(service).to receive(:check_software_component_associations)
        service.call
      end

      it 'returns software component associations count' do
        allow(Cmdb::Contract).to receive_message_chain(:where, :count).and_return(2)
        allow(Catalog::Item).to receive_message_chain(:where, :count).and_return(5)

        result = service.call

        expect(result).to eq({
          purchase_orders: 0,
          contracts: 2,
          service_items: 5
        })
      end

      it 'queries with correct JSON extraction for software_component_id' do
        contracts_relation = double('ContractRelation')
        items_relation = double('ItemsRelation')

        expect(Cmdb::Contract).to receive(:where).with(d42_application_id: [123]).and_return(contracts_relation)
        expect(contracts_relation).to receive(:count).and_return(2)
        expect(Catalog::Item).to receive(:where).with(
          "JSON_UNQUOTE(JSON_EXTRACT(configs, '$.software_component_id')) IN (?)",
          ['123']
        ).and_return(items_relation)
        expect(items_relation).to receive(:count).and_return(5)

        service.call
      end

      context 'with multiple software component IDs' do
        let(:type_id) { [456, 789] }

        it 'queries for all software component IDs' do
          contracts_relation = double('ContractRelation')
          items_relation = double('ItemsRelation')

          expect(Cmdb::Contract).to receive(:where).with(d42_application_id: [456, 789]).and_return(contracts_relation)
          expect(contracts_relation).to receive(:count).and_return(4)
          expect(Catalog::Item).to receive(:where).with(
            "JSON_UNQUOTE(JSON_EXTRACT(configs, '$.software_component_id')) IN (?)",
            %w[456 789]
          ).and_return(items_relation)
          expect(items_relation).to receive(:count).and_return(8)

          result = service.call

          expect(result[:contracts]).to eq(4)
          expect(result[:service_items]).to eq(8)
        end
      end
    end

    context 'when type is hardware_model' do
      let(:type) { Itam::Constants::ENTITY_TYPES[:hardware_model] }
      let(:type_id) { 789 }

      it 'calls check_hardware_model_associations' do
        expect(service).to receive(:check_hardware_model_associations)
        service.call
      end

      it 'returns hardware model associations count' do
        items_relation = double('ItemsRelation')
        allow(Catalog::Item).to receive(:where).and_return(items_relation)
        allow(items_relation).to receive(:count).and_return(7)

        result = service.call

        expect(result).to eq({
          purchase_orders: 0,
          contracts: 0,
          service_items: 7
        })
      end

      it 'queries with correct JSON extraction for hardware_model_id' do
        items_relation = double('ItemsRelation')
        expect(Catalog::Item).to receive(:where).with(
          "JSON_UNQUOTE(JSON_EXTRACT(configs, '$.hardware_model_id')) IN (?)",
          ['789']
        ).and_return(items_relation)
        expect(items_relation).to receive(:count).and_return(7)

        service.call
      end

      context 'with multiple hardware model IDs' do
        let(:type_id) { [789, 101] }

        it 'queries for all hardware model IDs' do
          items_relation = double('ItemsRelation')
          expect(Catalog::Item).to receive(:where).with(
            "JSON_UNQUOTE(JSON_EXTRACT(configs, '$.hardware_model_id')) IN (?)",
            %w[789 101]
          ).and_return(items_relation)
          expect(items_relation).to receive(:count).and_return(10)

          result = service.call
          expect(result[:service_items]).to eq(10)
        end
      end
    end

    context 'when type is physical_subtype' do
      let(:type) { Itam::Constants::ENTITY_TYPES[:physical_subtype] }
      let(:type_id) { 10 }

      it 'calls check_physical_subtype_associations' do
        expect(service).to receive(:check_physical_subtype_associations)
        service.call
      end

      it 'returns physical subtype associations count' do
        items_relation = double('ItemsRelation')
        allow(Catalog::Item).to receive(:where).and_return(items_relation)
        allow(items_relation).to receive(:count).and_return(4)

        result = service.call

        expect(result).to eq({
          purchase_orders: 0,
          contracts: 0,
          service_items: 4
        })
      end

      it 'queries with correct JSON extraction for physicalsubtype_id' do
        items_relation = double('ItemsRelation')
        expect(Catalog::Item).to receive(:where).with(
          "JSON_UNQUOTE(JSON_EXTRACT(configs, '$.physicalsubtype_id')) IN (?)",
          ['10']
        ).and_return(items_relation)
        expect(items_relation).to receive(:count).and_return(4)

        service.call
      end

      context 'with multiple physical subtype IDs' do
        let(:type_id) { [10, 20] }

        it 'queries for all physical subtype IDs' do
          items_relation = double('ItemsRelation')
          expect(Catalog::Item).to receive(:where).with(
            "JSON_UNQUOTE(JSON_EXTRACT(configs, '$.physicalsubtype_id')) IN (?)",
            %w[10 20]
          ).and_return(items_relation)
          expect(items_relation).to receive(:count).and_return(6)

          result = service.call
          expect(result[:service_items]).to eq(6)
        end
      end
    end

    context 'when type is invalid' do
      let(:type) { 999 }

      it 'returns error hash' do
        result = service.call
        expect(result).to eq({ error: 'Invalid entity type' })
      end
    end
  end

  describe 'private methods' do
    describe '#check_vendor_associations' do
      let(:type) { Itam::Constants::ENTITY_TYPES[:vendor] }

      it 'queries purchase orders with correct vendor IDs' do
        purchase_orders_relation = double('PurchaseOrderRelation')
        contracts_relation = double('ContractRelation')

        expect(Pom::PurchaseOrder).to receive(:where).with(d42_vendor_id: [123]).and_return(purchase_orders_relation)
        expect(purchase_orders_relation).to receive(:count).and_return(3)
        expect(Cmdb::Contract).to receive(:where).with(d42_vendor_id: [123]).and_return(contracts_relation)
        expect(contracts_relation).to receive(:count).and_return(2)

        result = service.send(:check_vendor_associations)

        expect(result[:purchase_orders]).to eq(3)
        expect(result[:contracts]).to eq(2)
        expect(result[:service_items]).to eq(0)
      end
    end

    describe '#check_software_component_associations' do
      let(:type) { Itam::Constants::ENTITY_TYPES[:software_component] }
      let(:type_id) { 456 }

      it 'queries contracts and service items with correct IDs' do
        contracts_relation = double('ContractRelation')
        items_relation = double('ItemsRelation')

        expect(Cmdb::Contract).to receive(:where).with(d42_application_id: [456]).and_return(contracts_relation)
        expect(contracts_relation).to receive(:count).and_return(2)
        expect(Catalog::Item).to receive(:where).with(
          "JSON_UNQUOTE(JSON_EXTRACT(configs, '$.software_component_id')) IN (?)",
          ['456']
        ).and_return(items_relation)
        expect(items_relation).to receive(:count).and_return(5)

        result = service.send(:check_software_component_associations)

        expect(result[:purchase_orders]).to eq(0)
        expect(result[:contracts]).to eq(2)
        expect(result[:service_items]).to eq(5)
      end
    end

    describe '#check_hardware_model_associations' do
      let(:type) { Itam::Constants::ENTITY_TYPES[:hardware_model] }
      let(:type_id) { 789 }

      it 'queries catalog items with JSON extraction for hardware_model_id' do
        items_relation = double('ItemsRelation')
        expect(Catalog::Item).to receive(:where).with(
          "JSON_UNQUOTE(JSON_EXTRACT(configs, '$.hardware_model_id')) IN (?)",
          ['789']
        ).and_return(items_relation)
        expect(items_relation).to receive(:count).and_return(7)

        result = service.send(:check_hardware_model_associations)

        expect(result[:purchase_orders]).to eq(0)
        expect(result[:contracts]).to eq(0)
        expect(result[:service_items]).to eq(7)
      end
    end

    describe '#check_physical_subtype_associations' do
      let(:type) { Itam::Constants::ENTITY_TYPES[:physical_subtype] }
      let(:type_id) { 10 }

      it 'queries catalog items with JSON extraction for physicalsubtype_id' do
        items_relation = double('ItemsRelation')
        expect(Catalog::Item).to receive(:where).with(
          "JSON_UNQUOTE(JSON_EXTRACT(configs, '$.physicalsubtype_id')) IN (?)",
          ['10']
        ).and_return(items_relation)
        expect(items_relation).to receive(:count).and_return(4)

        result = service.send(:check_physical_subtype_associations)

        expect(result[:purchase_orders]).to eq(0)
        expect(result[:contracts]).to eq(0)
        expect(result[:service_items]).to eq(4)
      end
    end
  end
end

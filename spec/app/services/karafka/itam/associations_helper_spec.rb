# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Karafka::Itam::AssociationsHelper, type: :service do
  # Create a test class that includes the helper module
  let(:test_class) do
    Class.new do
      include Karafka::Itam::AssociationsHelper
    end
  end
  let(:helper_instance) { test_class.new }

  describe 'ASSOCIATION_CONFIGS' do
    it 'contains expected association types' do
      expect(described_class::ASSOCIATION_CONFIGS.keys).to contain_exactly(:tpcr, :po, :contract)
    end

    it 'has proper configuration for tpcr' do
      config = described_class::ASSOCIATION_CONFIGS[:tpcr]
      expect(config).to have_key(:model_class)
      expect(config).to have_key(:type_transform)
      expect(config[:type_transform].call('device')).to eq('devices')
    end

    it 'has proper configuration for po with overrides' do
      config = described_class::ASSOCIATION_CONFIGS[:po]
      expect(config[:type_column]).to eq(:module_id)
      expect(config[:active_constant]).to eq(:MODULE_TYPES)
      expect(config[:archived_constant]).to eq(:ARCHIVED_MODULE_TYPES)
    end

    it 'has proper configuration for contract' do
      config = described_class::ASSOCIATION_CONFIGS[:contract]
      expect(config).to have_key(:model_class)
    end

    it 'model_class lambda for tpcr returns correct class' do
      config = described_class::ASSOCIATION_CONFIGS[:tpcr]
      model_class = config[:model_class].call
      expect(model_class).to eq(::Itam::Cmdb::Request)
    end

    it 'model_class lambda for po returns correct class' do
      config = described_class::ASSOCIATION_CONFIGS[:po]
      model_class = config[:model_class].call
      expect(model_class).to eq(::Pom::PurchaseOrderAssociation)
    end

    it 'model_class lambda for contract returns correct class' do
      config = described_class::ASSOCIATION_CONFIGS[:contract]
      model_class = config[:model_class].call
      expect(model_class).to eq(::Cmdb::ContractItem)
    end
  end

  describe 'ASSOCIATION_DEFAULTS' do
    it 'defines default configuration values' do
      defaults = described_class::ASSOCIATION_DEFAULTS
      expect(defaults[:type_column]).to eq(:item_type)
      expect(defaults[:id_column]).to eq(:item_id)
      expect(defaults[:active_constant]).to eq(:ITEM_TYPE)
      expect(defaults[:archived_constant]).to eq(:ARCHIVED_ITEM_TYPE)
    end
  end

  describe '#check_for_active_associations' do
    let(:entity_name) { 'device' }
    let(:model) { { 'id' => 123, 'archivedobject_id' => nil } }

    context 'when active associations exist' do
      before do
        allow(helper_instance).to receive(:association_exists?)
          .with(:tpcr, :active, entity_name: entity_name, model: model, archived: false)
          .and_return(true)
        allow(helper_instance).to receive(:association_exists?)
          .with(:po, :active, entity_name: entity_name, model: model, archived: false)
          .and_return(false)
        allow(helper_instance).to receive(:association_exists?)
          .with(:contract, :active, entity_name: entity_name, model: model, archived: false)
          .and_return(false)
      end

      it 'returns true when at least one association exists' do
        result = helper_instance.send(:check_for_active_associations, entity_name: entity_name, model: model)
        expect(result).to be true
      end
    end

    context 'when no active associations exist' do
      before do
        allow(helper_instance).to receive(:association_exists?).and_return(false)
      end

      it 'returns false' do
        result = helper_instance.send(:check_for_active_associations, entity_name: entity_name, model: model)
        expect(result).to be false
      end
    end

    context 'when multiple associations exist' do
      before do
        allow(helper_instance).to receive(:association_exists?)
          .with(:tpcr, :active, entity_name: entity_name, model: model, archived: false)
          .and_return(true)
        allow(helper_instance).to receive(:association_exists?)
          .with(:po, :active, entity_name: entity_name, model: model, archived: false)
          .and_return(true)
        allow(helper_instance).to receive(:association_exists?)
          .with(:contract, :active, entity_name: entity_name, model: model, archived: false)
          .and_return(false)
      end

      it 'returns true when multiple associations exist' do
        result = helper_instance.send(:check_for_active_associations, entity_name: entity_name, model: model)
        expect(result).to be true
      end
    end
  end

  describe '#check_for_archived_associations' do
    let(:entity_name) { 'device' }
    let(:model) { { 'id' => 123, 'archivedobject_id' => 456 } }

    context 'when archived associations exist' do
      before do
        allow(helper_instance).to receive(:association_exists?)
          .with(:tpcr, :archived, entity_name: entity_name, model: model, archived: false)
          .and_return(true)
        allow(helper_instance).to receive(:association_exists?)
          .with(:po, :archived, entity_name: entity_name, model: model, archived: false)
          .and_return(false)
        allow(helper_instance).to receive(:association_exists?)
          .with(:contract, :archived, entity_name: entity_name, model: model, archived: false)
          .and_return(false)
      end

      it 'returns true when at least one archived association exists' do
        result = helper_instance.send(:check_for_archived_associations, entity_name: entity_name, model: model)
        expect(result).to be true
      end
    end

    context 'when no archived associations exist' do
      before do
        allow(helper_instance).to receive(:association_exists?).and_return(false)
      end

      it 'returns false' do
        result = helper_instance.send(:check_for_archived_associations, entity_name: entity_name, model: model)
        expect(result).to be false
      end
    end
  end

  describe '#association_exists?' do
    let(:entity_name) { 'device' }
    let(:model) { { 'id' => 123, 'archivedobject_id' => nil } }
    let(:mock_model_class) { double('ModelClass') }
    let(:item_type_id) { 10 }

    before do
      allow(helper_instance).to receive(:resolved_config).with(:tpcr).and_return(
        type_column: :item_type,
        id_column: :item_id,
        active_constant: :ITEM_TYPE,
        archived_constant: :ARCHIVED_ITEM_TYPE,
        model_class: -> { mock_model_class },
        type_transform: ->(type) { type.pluralize }
      )
      allow(helper_instance).to receive(:fetch_item_type_id)
        .with(:tpcr, :active, entity_name: entity_name)
        .and_return(item_type_id)
    end

    context 'when checking active associations' do
      it 'queries the model class with correct parameters' do
        expect(mock_model_class).to receive(:exists?)
          .with(item_type: item_type_id, item_id: 123)
          .and_return(true)

        result = helper_instance.send(:association_exists?, :tpcr, :active, entity_name: entity_name, model: model)
        expect(result).to be true
      end
    end

    context 'when checking archived associations' do
      let(:archived_model) { { 'id' => 123, 'archivedobject_id' => 456 } }

      it 'uses archivedobject_id when archived is true' do
        expect(mock_model_class).to receive(:exists?)
          .with(item_type: item_type_id, item_id: 456)
          .and_return(true)

        result = helper_instance.send(:association_exists?, :tpcr, :active, 
                                     entity_name: entity_name, model: archived_model, archived: true)
        expect(result).to be true
      end
    end

    context 'when config is not found' do
      before do
        allow(helper_instance).to receive(:resolved_config).with(:invalid).and_return(nil)
      end

      it 'returns false' do
        result = helper_instance.send(:association_exists?, :invalid, :active, entity_name: entity_name, model: model)
        expect(result).to be false
      end
    end

    context 'when item_type_id is not found' do
      before do
        allow(helper_instance).to receive(:fetch_item_type_id).and_return(nil)
      end

      it 'returns false' do
        result = helper_instance.send(:association_exists?, :tpcr, :active, entity_name: entity_name, model: model)
        expect(result).to be false
      end
    end

    context 'when association does not exist in database' do
      it 'returns false' do
        expect(mock_model_class).to receive(:exists?)
          .with(item_type: item_type_id, item_id: 123)
          .and_return(false)

        result = helper_instance.send(:association_exists?, :tpcr, :active, entity_name: entity_name, model: model)
        expect(result).to be false
      end
    end
  end

  describe '#fetch_item_type_id' do
    let(:entity_name) { 'device' }
    let(:mock_model_class) { double('ModelClass') }
    let(:item_type_constant) { { 'devices' => 10, 'archived_devices' => 20 } }

    before do
      allow(helper_instance).to receive(:resolved_config).with(:tpcr).and_return(
        type_column: :item_type,
        id_column: :item_id,
        active_constant: :ITEM_TYPE,
        archived_constant: :ARCHIVED_ITEM_TYPE,
        model_class: -> { mock_model_class },
        type_transform: ->(type) { type.pluralize }
      )
    end

    context 'when fetching active item type id' do
      before do
        allow(mock_model_class).to receive(:const_get).with(:ITEM_TYPE).and_return(item_type_constant)
      end

      it 'applies type transformation and returns correct id' do
        result = helper_instance.send(:fetch_item_type_id, :tpcr, :active, entity_name: entity_name)
        expect(result).to eq(10)
      end
    end

    context 'when fetching archived item type id' do
      before do
        allow(mock_model_class).to receive(:const_get).with(:ARCHIVED_ITEM_TYPE).and_return(item_type_constant)
      end

      it 'prefixes with "archived_" and applies transformation' do
        result = helper_instance.send(:fetch_item_type_id, :tpcr, :archived, entity_name: entity_name)
        expect(result).to eq(20)
      end
    end

    context 'when config is not found' do
      before do
        allow(helper_instance).to receive(:resolved_config).with(:invalid).and_return(nil)
      end

      it 'returns nil' do
        result = helper_instance.send(:fetch_item_type_id, :invalid, :active, entity_name: entity_name)
        expect(result).to be_nil
      end
    end

    context 'when type transformation is not configured' do
      before do
        allow(helper_instance).to receive(:resolved_config).with(:contract).and_return(
          type_column: :item_type,
          id_column: :item_id,
          active_constant: :ITEM_TYPE,
          archived_constant: :ARCHIVED_ITEM_TYPE,
          model_class: -> { mock_model_class },
          type_transform: nil
        )
        allow(mock_model_class).to receive(:const_get).with(:ITEM_TYPE).and_return({ 'device' => 15 })
      end

      it 'uses entity name without transformation' do
        result = helper_instance.send(:fetch_item_type_id, :contract, :active, entity_name: entity_name)
        expect(result).to eq(15)
      end
    end

    context 'when entity type is not found in constant' do
      before do
        allow(mock_model_class).to receive(:const_get).with(:ITEM_TYPE).and_return({ 'other_type' => 99 })
      end

      it 'returns nil' do
        result = helper_instance.send(:fetch_item_type_id, :tpcr, :active, entity_name: entity_name)
        expect(result).to be_nil
      end
    end
  end

  describe '#resolved_config' do
    it 'merges defaults with tpcr config' do
      config = helper_instance.send(:resolved_config, :tpcr)
      expect(config[:type_column]).to eq(:item_type) # from defaults
      expect(config[:id_column]).to eq(:item_id) # from defaults
      expect(config).to have_key(:type_transform) # from tpcr config
    end

    it 'merges defaults with po config and preserves overrides' do
      config = helper_instance.send(:resolved_config, :po)
      expect(config[:type_column]).to eq(:module_id) # override from po config
      expect(config[:active_constant]).to eq(:MODULE_TYPES) # override from po config
      expect(config[:id_column]).to eq(:item_id) # from defaults
    end

    it 'merges defaults with contract config' do
      config = helper_instance.send(:resolved_config, :contract)
      expect(config[:type_column]).to eq(:item_type) # from defaults
      expect(config[:id_column]).to eq(:item_id) # from defaults
      expect(config).to have_key(:model_class) # from contract config
    end

    it 'returns nil for invalid association type' do
      config = helper_instance.send(:resolved_config, :invalid_type)
      expect(config).to be_nil
    end
  end
end

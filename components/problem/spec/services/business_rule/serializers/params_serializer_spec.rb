# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Problem::Services::BusinessRule::Serializers::ParamsSerializer, type: :service do
  let(:entity) { { status: 1, priority: 2, description: 'Test' } }
  let(:options) { { current_action: :update } }
  let(:serializer) { described_class.new(entity: entity, options: options) }

  describe '#initialize' do
    it 'sets entity correctly' do
      expect(serializer.instance_variable_get(:@entity)).to eq(entity)
    end

    it 'sets options correctly' do
      expect(serializer.instance_variable_get(:@options)).to eq(options)
    end
  end

  describe '#extract_field_value' do
    it 'extracts field value when field exists' do
      allow(serializer).to receive(:respond_to?).with(:status, true).and_return(true)
      allow(serializer).to receive(:safe_send).and_return(1)

      result = {}
      serializer.send(:extract_field_value, :status, result)

      expect(result['status']).to eq(1)
    end

    it 'handles field when entity has key' do
      result = {}
      serializer.send(:extract_field_value, :status, result)

      expect(result['status']).to eq(1)
    end

    it 'does not add field when key is missing' do
      result = {}
      serializer.send(:extract_field_value, :nonexistent, result)

      expect(result).to be_empty
    end
  end

  describe '#config_item_ids' do
    it 'returns get_ci_list when assets key exists' do
      entity_with_assets = { assets: [1, 2, 3] }
      serializer = described_class.new(entity: entity_with_assets, options: options)
      allow(serializer).to receive(:get_ci_list).and_return([1, 2, 3])

      result = serializer.send(:config_item_ids)

      expect(result).to eq([1, 2, 3])
    end

    it 'returns cmdb_requests_attributes when assets key does not exist' do
      entity_with_cmdb = { cmdb_requests_attributes: { item_ids: [4, 5] } }
      serializer = described_class.new(entity: entity_with_cmdb, options: options)

      result = serializer.send(:config_item_ids)

      expect(result).to eq([4, 5])
    end

    it 'returns empty array when neither assets nor cmdb_requests_attributes exist' do
      entity_empty = {}
      serializer = described_class.new(entity: entity_empty, options: options)

      result = serializer.send(:config_item_ids)

      expect(result).to eq([])
    end
  end

  describe '#get_ci_list' do
    it 'returns empty array when assets is not present' do
      entity_empty = {}
      serializer = described_class.new(entity: entity_empty, options: options)

      result = serializer.send(:get_ci_list)

      expect(result).to eq([])
    end

    it 'queries config_items for display_ids' do
      entity_with_assets = { assets: [1, 2, 3] }
      serializer = described_class.new(entity: entity_with_assets, options: options)
      config_items = double('ConfigItemRelation')
      allow(Account.current).to receive(:config_items).and_return(config_items)
      allow(config_items).to receive(:where).and_return(config_items)
      allow(config_items).to receive(:ids).and_return([1, 2, 3])

      result = serializer.send(:get_ci_list)

      expect(result).to eq([1, 2, 3])
    end
  end
end

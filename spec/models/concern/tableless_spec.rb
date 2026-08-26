# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Tableless do
  before_all do
    class DummyModel < ApplicationRecord
      include Tableless

      attribute :name, :string
      attribute :email, :string
    end
  end

  let(:dummy) { DummyModel.new(name: 'Test', email: 'test@example.com') }

  describe 'ClassMethods' do
    it 'returns an empty array for destroy_all' do
      expect(DummyModel.destroy_all).to eq([])
    end

    it 'returns an empty array for _query_by_sql' do
      expect(DummyModel._query_by_sql('SELECT * FROM dummy_models')).to eq([])
    end

    it 'returns a DummyAdapter for connection' do
      expect(DummyModel.connection).to be_a(Tableless::DummyAdapter)
    end

    it 'returns attribute names' do
      expect(DummyModel.attribute_names).to include('name', 'email')
    end
  end

  describe 'InstanceMethods' do
    it 'reloads the model' do
      expect(dummy.reload).to be_a(DummyModel)
    end

    it 'updates attributes' do
      dummy.update(name: 'Updated')
      expect(dummy.name).to eq('Updated')
    end

    it 'destroys the model' do
      dummy.destroy
      expect(dummy).to be_destroyed
    end
  end

  describe Tableless::DummyAdapter do
    let(:adapter) { Tableless::DummyAdapter.new(nil) }

    it 'returns a schema cache' do
      expect(adapter.schema_cache).to be_a(Tableless::SchemaCache)
    end

    it 'returns a db_config' do
      expect(adapter.db_config.adapter).to eq(:dummy)
    end
  end

  describe Tableless::SchemaCache do
    let(:schema_cache) { Tableless::SchemaCache.new }

    it 'returns an empty hash for columns_hash' do
      expect(schema_cache.columns_hash('dummy_models')).to eq({})
    end

    it 'returns true for columns_hash?' do
      expect(schema_cache.columns_hash?('dummy_models')).to be true
    end

    it 'returns false for data_source_exists?' do
      expect(schema_cache.data_source_exists?('dummy_models')).to be false
    end

    it 'returns true for clear_data_source_cache!' do
      expect(schema_cache.clear_data_source_cache!('dummy_models')).to be true
    end
  end
end

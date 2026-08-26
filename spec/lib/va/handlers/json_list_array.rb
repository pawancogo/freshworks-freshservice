# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Va::Handlers::JsonListArray do
  let(:condition) { double('Condition', db_column: 'json_column') }
  let(:rule_hash) { { name: 'dummy_rule' } }

  let(:handler) do
    Class.new(described_class) do
      attr_writer :value
      attr_reader :value
    end.new(condition, rule_hash)
  end

  describe '#filter_query_any_of' do
    context 'when value contains multiple elements' do
      let(:value) { %w[value1 value2] }

      it 'returns a SQL query with OR conditions' do
        handler.value = value
        expected_query = " ( JSON_CONTAINS(json_column->'$.data', '[\"value1\"]') OR JSON_CONTAINS(json_column->'$.data', '[\"value2\"]') ) "
        expect(handler.send(:filter_query_any_of).map(&:squish)).to eq([expected_query.squish])
      end
    end

    context 'when value contains a single element' do
      let(:value) { ['value1'] }

      it 'returns a SQL query without OR conditions' do
        handler.value = value
        expected_query = " JSON_CONTAINS(json_column->'$.data', '[\"value1\"]') "
        expect(handler.send(:filter_query_any_of)).to eq([expected_query])
      end
    end

    context 'when value is empty' do
      let(:value) { [] }

      it 'returns [nil]' do
        handler.value = value
        expect(handler.send(:filter_query_any_of)).to eq([nil])
      end
    end
  end

  describe '#filter_query_none_of' do
    context 'when value contains multiple elements' do
      let(:value) { %w[value1 value2] }

      it 'returns a SQL query with AND conditions' do
        handler.value = value
        expected_query = " ( JSON_SEARCH(json_column->'$.data', 'one', 'value1') IS NULL AND JSON_SEARCH(json_column->'$.data', 'one', 'value2') IS NULL ) "
        expect(handler.send(:filter_query_none_of).map(&:squish)).to eq([expected_query.squish])
      end
    end

    context 'when value contains a single element' do
      let(:value) { ['value1'] }

      it 'returns a SQL query without AND conditions' do
        handler.value = value
        expected_query = " JSON_SEARCH(json_column->'$.data', 'one', 'value1') IS NULL "
        expect(handler.send(:filter_query_none_of)).to eq([expected_query])
      end
    end

    context 'when value is empty' do
      let(:value) { [] }

      it 'returns [nil]' do
        handler.value = value
        expect(handler.send(:filter_query_none_of)).to eq([nil])
      end
    end
  end
end

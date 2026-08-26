# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Workflow::Evaluators::ReaderEvaluator, type: :unit do
  let(:reader_evaluator) { described_class.new }
  let(:objects) { { 'parent_key' => { 'foo' => { 'bar' => 'baz' }, 'single' => 123 } } } # REPLACE SAMPLE OBJECT STRUCTURE AS NEEDED
  let(:filter_condition) { { name: 'foo.bar', parent_value: 'parent_key' } } # REPLACE FILTER AS NEEDED
  let(:sort_order) { nil }

  describe '#filter_objects' do
    context 'when node_value is a nested hash structure' do
      it 'returns the value for provided key path' do
        result = reader_evaluator.filter_objects(objects, filter_condition, sort_order)
        expect(result).to eq('baz')
      end
    end

    context 'when node_value is missing a key' do
      it 'returns nil for unknown nested key' do
        fc = { name: 'foo.baz', parent_value: 'parent_key' } # baz does not exist
        result = reader_evaluator.filter_objects(objects, fc, sort_order)
        expect(result).to be_nil
      end
    end

    context 'when node_value is nil' do
      it 'returns []' do
        objs = { 'parent_key' => nil }
        result = reader_evaluator.filter_objects(objs, filter_condition, sort_order)
        expect(result).to eq([])
      end
    end

    context 'when name is a flat key' do
      it 'returns direct value for flat key' do
        fc = { name: 'single', parent_value: 'parent_key' }
        result = reader_evaluator.filter_objects(objects, fc, sort_order)
        expect(result).to eq(123)
      end
    end

    context 'when node_value.blank?' do
      it 'returns [] if node_value.blank? is true' do
        fc = { name: 'foo.bar', parent_value: 'missing_key' }
        result = reader_evaluator.filter_objects(objects, fc, sort_order)
        expect(result).to eq([])
      end
    end
  end

  describe '#get_values' do
    it 'returns input as is for array input' do
      arr = [1, 2, 3]
      expect(reader_evaluator.get_values(arr)).to eq(arr)
    end

    it 'returns input as is for hash input' do
      hash = { test: 'val' }
      expect(reader_evaluator.get_values(hash)).to eq(hash)
    end

    it 'returns input as is for string input' do
      string = 'sample string'
      expect(reader_evaluator.get_values(string)).to eq('sample string')
    end

    it 'returns nil for nil input' do
      expect(reader_evaluator.get_values(nil)).to be_nil
    end
  end
end

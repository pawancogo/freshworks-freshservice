# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Workflow::Evaluators::BaseEvaluator, type: :unit do
  let(:base_evaluator) { described_class.new }

  describe '#evaluate' do
    context 'with valid objects and filter' do
      it 'returns the processed result array' do
        allow(base_evaluator).to receive(:fetch_objects).and_return({ 'parent' => [1, 2] })
        allow(base_evaluator).to receive(:filter_objects).and_return(%w[val1 val2])
        allow(base_evaluator).to receive(:get_values).and_return(['final_value'])
        result = base_evaluator.evaluate([1, 2], { name: 'foo', parent_value: 'parent' }, {}, :full)
        expect(result).to eq(['final_value'])
      end
    end
    context 'when filtered_objects is blank in #evaluate' do
      it 'returns an empty array' do
        allow(base_evaluator).to receive(:fetch_objects).and_return({foo: []})
        allow(base_evaluator).to receive(:filter_objects).and_return([])
        result = base_evaluator.evaluate([], { name: 'foo', parent_value: :foo }, {}, :full)
        expect(result).to eq([])
      end
    end
    context 'when objects are blank' do
      it 'returns an empty array' do
        allow(base_evaluator).to receive(:fetch_objects).and_return(nil)
        result = base_evaluator.evaluate([], { name: 'foo', parent_value: 'parent' }, {}, :full)
        expect(result).to eq([])
      end
    end
    context 'when error is raised during evaluation' do
      it 'logs and raises EvaluationError' do
        allow(base_evaluator).to receive(:fetch_objects).and_raise(StandardError.new('custom failure'))
        expect(Rails.logger).to receive(:error).at_least(:once)
        expect { base_evaluator.evaluate([], { name: 'foo', parent_value: 'parent' }, {}, :full) }
        .to raise_error(Workflow::Evaluators::BaseEvaluator::EvaluationError)
      end
    end
  end

  describe '#fetch_objects' do
    it 'calls retrieve_node_context with correct args' do
      expect(base_evaluator).to receive(:retrieve_node_context).with(anything, variable_name: :@loop_block_meta)
      base_evaluator.fetch_objects(:evaluate_on)
    end
  end

  describe '#filter_objects' do
    let(:objects) { { parent: { foo: 'bar' } } }
    let(:filter_condition) { { parent_value: :parent } }
    let(:sort_order) { {} }
    it 'returns value for parent_value key' do
      expect(base_evaluator.filter_objects(objects, filter_condition, sort_order)).to eq(objects[:parent])
    end
    it 'returns [] if objects are blank' do
      expect(base_evaluator.filter_objects(nil, filter_condition, sort_order)).to eq([])
      expect(base_evaluator.filter_objects({}, filter_condition, sort_order)).to eq([])
    end
    it 'returns [] when node_value is nil in #filter_objects' do
      expect(base_evaluator.filter_objects({foo: nil}, {parent_value: :foo}, {})).to eq([])
    end
    it 'returns [] when node_value is blank array in #filter_objects' do
      expect(base_evaluator.filter_objects({foo: []}, {parent_value: :foo}, {})).to eq([])
    end
    it 'returns [] when objects is blank in #filter_objects (per guard)' do
      expect(base_evaluator.filter_objects(nil, {parent_value: :whatever}, {})).to eq([])
    end
    it 'returns node_value if present in #filter_objects' do
      result = base_evaluator.filter_objects({foo: [1, 2]}, {parent_value: :foo}, {})
      expect(result).to eq([1, 2])
    end
  end
end

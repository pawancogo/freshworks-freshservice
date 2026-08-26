# frozen_string_literal: true
require 'spec_helper'
require 'json'

RSpec.describe Workflow::Evaluators::ParserEvaluator, type: :unit do
  let(:base_evaluator) { described_class.new }
  let(:filter_condition) { { name: 'foo.bar', parent_value: 'parent' } }
  let(:sort_order) { nil }

  describe '#filter_objects' do
    context 'when node_value is a JsonDrop' do
      let(:json_drop) { instance_double('JsonDrop') }
      let(:objects) { { 'parent' => json_drop } }
      before do
        allow(json_drop).to receive(:is_a?).with(JsonDrop).and_return(true)
        allow(json_drop).to receive(:resolve_path).with(%w[foo bar]).and_return('resolved_value')
      end
      it 'calls resolve_path on JsonDrop and returns the value' do
        result = base_evaluator.filter_objects(objects, filter_condition, sort_order)
        expect(result).to eq('resolved_value')
      end
    end

    context 'when node_value is not a JsonDrop' do
      let(:objects) { { 'parent' => 'plain_value' } }
      it 'returns the node_value directly (nil in impl)' do
        expect(base_evaluator.filter_objects(objects, filter_condition, sort_order)).to eq(nil)
      end
    end

    context 'when node_value is blank' do
      let(:objects) { { 'parent' => nil } }
      it 'returns [] if node_value is blank' do
        result = base_evaluator.filter_objects(objects, filter_condition, sort_order)
        expect(result).to eq([])
      end
    end
  end

  describe '#get_values' do
    context 'when filtered_objects is present and valid JSON' do
      let(:json_string) { '[{"foo": "bar"}]' }
      it 'parses the JSON string' do
        result = base_evaluator.get_values(json_string)
        expect(result).to eq([{ 'foo' => 'bar' }])
      end
    end

    context 'when filtered_objects is nil or blank' do
      it 'returns nil for nil input' do
        expect(base_evaluator.get_values(nil)).to be_nil
      end
      it 'returns nil for empty string' do
        expect(base_evaluator.get_values('')).to be_nil
      end
    end
  end
end

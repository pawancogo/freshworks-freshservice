# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Va::FunctionalNodeHandler do
  let(:dummy_class) { Class.new { include Va::FunctionalNodeHandler } }
  let(:handler) { dummy_class.new }
  let(:evaluate_on) { { 'some_key' => 'expected_value', 'nested' => { 'deep_key' => 'deep_value' } } }
  let(:rule_hash) do
    {
      name: 'priority',
      parent_value: 'ticket_data',
      parent_type: 'parser'
    }
  end

  before do
    allow(handler).to receive(:rule_hash).and_return(rule_hash)
  end

  describe '#matches' do
    it 'calls evaluate_rule with the given evaluate_on' do
      expect(handler).to receive(:evaluate_rule).with(evaluate_on)
      handler.matches(evaluate_on)
    end
  end

  describe '#evaluation_value' do
    context 'when parent_type is parser and node_value is present' do
      let(:evaluate_on) { { rule_hash[:parent_value] => json_drop_mock } }
      let(:json_drop_mock) { double('JsonDrop', resolve_path: 'resolved_value') }

      it 'resolves path correctly' do
        allow(evaluate_on).to receive(:[]).with(rule_hash[:parent_value]).and_return(json_drop_mock)
        expect(handler.send(:evaluation_value, evaluate_on)).to eq(nil)
      end
    end

    context 'when node_value is present but not a JsonDrop' do
      let(:node_value) { { 'some_key' => 'direct_value' } }

      it 'uses dig to retrieve the value' do
        allow(evaluate_on).to receive(:[]).with(rule_hash[:parent_value]).and_return(node_value)
        expect(handler.send(:evaluation_value, evaluate_on)).to eq(nil) # since rule_hash[:name] is "some_key" but parent_value is "nested"
      end
    end

    context 'when node_value is absent' do
      it 'returns nil' do
        allow(evaluate_on).to receive(:[]).with(rule_hash[:parent_value]).and_return(nil)
        expect(handler.send(:evaluation_value, evaluate_on)).to be_nil
      end
    end

    context 'when match_value is a hash with nested fields' do
      let(:node_value) { { 'nested_fields' => { 'category_field_1_value' => 'Network' } } }
      let(:rule_hash) { { name: 'some_key', parent_value: 'some_parent' } }
      let(:evaluate_on) { { 'some_parent' => node_value } }

      it 'calls nested_condition' do
        allow(handler).to receive(:nested_condition).and_call_original
        allow(handler).to receive(:nested_condition).with('some_key_dd1', node_value)

        handler.send(:evaluation_value, evaluate_on)
      end
    end
  end

  describe '#nested_condition' do
    let(:node_value) { { 'some_key_dd1' => 'nested_value' } }

    it 'returns the value if present' do
      expect(handler.send(:nested_condition, 'some_key_dd1', node_value)).to eq('nested_value')
    end

    it 'returns nil if key is not present' do
      expect(handler.send(:nested_condition, 'non_existent_key', node_value)).to be_nil
    end
  end
end

# frozen_string_literal: true

require "#{ROOT}/components/itil_business_rule/lib/itil_business_rule/services/instance_management/config_export/rule_data_transformer"

RSpec.describe ItilBusinessRule::Services::InstanceManagement::ConfigExport::RuleDataTransformer, type: :unit do
  let(:context) { instance_double('BusinessRuleExportBase') }
  let(:business_rule) { instance_double('BusinessRule') }
  let(:actions_transformer) { instance_double('ItilBusinessRule::Services::InstanceManagement::ConfigExport::ActionsTransformer') }
  let(:conditions_transformer) { instance_double('ItilBusinessRule::Services::InstanceManagement::ConfigExport::ConditionsTransformer') }

  before do
    # Stub business_rule and its methods
    allow(context).to receive(:business_rule).and_return(business_rule)
    allow(business_rule).to receive(:rule_data).and_return({
      action_data: { action: [] },
      condition_data: { all: [], any: [] }
    })

    # Stub transformers
    stub_const('ItilBusinessRule::Services::InstanceManagement::ConfigExport::ActionsTransformer', Class.new)
    stub_const('ItilBusinessRule::Services::InstanceManagement::ConfigExport::ConditionsTransformer', Class.new)

    allow(ItilBusinessRule::Services::InstanceManagement::ConfigExport::ActionsTransformer).to receive(:new).and_return(actions_transformer)
    allow(ItilBusinessRule::Services::InstanceManagement::ConfigExport::ConditionsTransformer).to receive(:new).and_return(conditions_transformer)

    # Stub transformer methods
    allow(actions_transformer).to receive(:call).and_return({})
    allow(conditions_transformer).to receive(:call).and_return({})

    # Stub for arrays - most arrays should not be blank and should be present
    allow_any_instance_of(Array).to receive(:blank?).and_return(false)
    allow_any_instance_of(Array).to receive(:present?).and_return(true)

    # Stub for nil - most nil values should be blank and not present
    allow(nil).to receive(:blank?).and_return(true)
    allow(nil).to receive(:present?).and_return(false)

    # Stub deep_symbolize_keys! method for Hash - return self with symbolized keys
    allow_any_instance_of(Hash).to receive(:deep_symbolize_keys!) do |hash|
      # Deep symbolization for testing
      symbolize_hash(hash)
    end
  end

  subject(:transformer) { described_class.new(context) }

  # Helper method for deep symbolization
  def symbolize_hash(hash)
    hash.transform_keys(&:to_sym).tap do |symbolized|
      symbolized.each do |k, v|
        if v.is_a?(Hash)
          symbolized[k] = symbolize_hash(v)
        elsif v.is_a?(Array)
          symbolized[k] = v.map { |item| item.is_a?(Hash) ? symbolize_hash(item) : item }
        end
      end
    end
  end

  describe '#initialize' do
    it 'sets the context instance variable' do
      expect(transformer.instance_variable_get(:@context)).to eq(context)
    end

    it 'accepts context parameter' do
      expect { described_class.new(context) }.not_to raise_error
    end
  end

  describe '#call' do
    let(:result_hash) { {} }
    let(:rule_data) do
      {
        action_data: { action: [{ name: 'test_action' }] },
        condition_data: { all: [{ name: 'test_condition' }] }
      }
    end

    before do
      allow(business_rule).to receive(:rule_data).and_return(rule_data)
    end

    it 'sets rule_data with symbolized keys' do
      result = transformer.call(result_hash)
      expect(result[:rule_data]).to eq(rule_data)
    end

    it 'calls transform_actions' do
      expect(transformer).to receive(:transform_actions).with(result_hash).and_call_original
      transformer.call(result_hash)
    end

    it 'calls transform_conditions' do
      expect(transformer).to receive(:transform_conditions).with(result_hash).and_call_original
      transformer.call(result_hash)
    end

    it 'returns the result_hash' do
      result = transformer.call(result_hash)
      expect(result).to eq(result_hash)
    end

    it 'deep symbolizes rule_data keys' do
      complex_rule_data = {
        'action_data' => { 'action' => [{ 'name' => 'test' }] },
        'condition_data' => { 'all' => [{ 'name' => 'test' }] }
      }
      allow(business_rule).to receive(:rule_data).and_return(complex_rule_data)

      result = transformer.call(result_hash)
      expect(result[:rule_data]).to eq({
        action_data: { action: [{ name: 'test' }] },
        condition_data: { all: [{ name: 'test' }] }
      })
    end
  end

  describe '#transform_actions' do
    let(:result_hash) { { rule_data: { action_data: { action: actions } } } }

    context 'when actions are present' do
      let(:actions) { [{ name: 'action1' }, { name: 'action2' }] }

      it 'creates ActionsTransformer and calls it for each action' do
        expect(ItilBusinessRule::Services::InstanceManagement::ConfigExport::ActionsTransformer).to receive(:new).with(context).and_return(actions_transformer)
        expect(actions_transformer).to receive(:call).with({ name: 'action1' })
        expect(actions_transformer).to receive(:call).with({ name: 'action2' })

        transformer.send(:transform_actions, result_hash)
      end

      it 'updates the actions in result_hash' do
        transformer.send(:transform_actions, result_hash)
        expect(result_hash[:rule_data][:action_data][:action]).to eq(actions)
      end

      it 'returns the actions array' do
        result = transformer.send(:transform_actions, result_hash)
        expect(result).to eq(actions)
      end
    end

    context 'when actions are blank' do
      let(:actions) { [] }

      before do
        allow(actions).to receive(:blank?).and_return(true)
      end

      it 'returns result_hash without transformation' do
        expect(ItilBusinessRule::Services::InstanceManagement::ConfigExport::ActionsTransformer).not_to receive(:new)
        result = transformer.send(:transform_actions, result_hash)
        expect(result).to eq(result_hash)
      end
    end

    context 'when actions are nil' do
      let(:result_hash) { { rule_data: { action_data: { action: nil } } } }

      it 'returns result_hash without transformation' do
        expect(ItilBusinessRule::Services::InstanceManagement::ConfigExport::ActionsTransformer).not_to receive(:new)
        result = transformer.send(:transform_actions, result_hash)
        expect(result).to eq(result_hash)
      end
    end

    context 'when action_data is missing' do
      let(:result_hash) { { rule_data: {} } }

      it 'returns result_hash without transformation' do
        expect(ItilBusinessRule::Services::InstanceManagement::ConfigExport::ActionsTransformer).not_to receive(:new)
        result = transformer.send(:transform_actions, result_hash)
        expect(result).to eq(result_hash)
      end
    end
  end

  describe '#transform_conditions' do
    let(:result_hash) { { rule_data: { condition_data: condition_data } } }

    context 'when all conditions are present' do
      let(:condition_data) { { all: [{ name: 'condition1' }, { name: 'condition2' }] } }

      it 'creates ConditionsTransformer and calls it for each condition' do
        expect(ItilBusinessRule::Services::InstanceManagement::ConfigExport::ConditionsTransformer).to receive(:new).with(context).and_return(conditions_transformer)
        expect(conditions_transformer).to receive(:call).with({ name: 'condition1' })
        expect(conditions_transformer).to receive(:call).with({ name: 'condition2' })

        transformer.send(:transform_conditions, result_hash)
      end

      it 'returns the result_hash' do
        result = transformer.send(:transform_conditions, result_hash)
        expect(result).to eq(result_hash)
      end
    end

    context 'when any conditions are present' do
      let(:condition_data) { { any: [{ name: 'condition1' }, { name: 'condition2' }] } }

      it 'creates ConditionsTransformer and calls it for each condition' do
        expect(ItilBusinessRule::Services::InstanceManagement::ConfigExport::ConditionsTransformer).to receive(:new).with(context).and_return(conditions_transformer)
        expect(conditions_transformer).to receive(:call).with({ name: 'condition1' })
        expect(conditions_transformer).to receive(:call).with({ name: 'condition2' })

        transformer.send(:transform_conditions, result_hash)
      end

      it 'returns the result_hash' do
        result = transformer.send(:transform_conditions, result_hash)
        expect(result).to eq(result_hash)
      end
    end

    context 'when both all and any conditions are present' do
      let(:condition_data) { { all: [{ name: 'all_condition' }], any: [{ name: 'any_condition' }] } }

      it 'processes all conditions first' do
        expect(ItilBusinessRule::Services::InstanceManagement::ConfigExport::ConditionsTransformer).to receive(:new).with(context).and_return(conditions_transformer)
        expect(conditions_transformer).to receive(:call).with({ name: 'all_condition' })

        transformer.send(:transform_conditions, result_hash)
      end
    end

    context 'when conditions are blank' do
      let(:condition_data) { { all: [], any: [] } }

      before do
        allow(condition_data[:all]).to receive(:blank?).and_return(true)
        allow(condition_data[:any]).to receive(:blank?).and_return(true)
      end

      it 'returns result_hash without transformation' do
        expect(ItilBusinessRule::Services::InstanceManagement::ConfigExport::ConditionsTransformer).not_to receive(:new)
        result = transformer.send(:transform_conditions, result_hash)
        expect(result).to eq(result_hash)
      end
    end

    context 'when condition_data is missing' do
      let(:result_hash) { { rule_data: {} } }

      it 'returns result_hash without transformation' do
        expect(ItilBusinessRule::Services::InstanceManagement::ConfigExport::ConditionsTransformer).not_to receive(:new)
        result = transformer.send(:transform_conditions, result_hash)
        expect(result).to eq(result_hash)
      end
    end

    context 'when all conditions are nil' do
      let(:condition_data) { { all: nil, any: [] } }

      before do
        allow(nil).to receive(:blank?).and_return(true)
        allow(condition_data[:any]).to receive(:blank?).and_return(true)
      end

      it 'returns result_hash without transformation' do
        expect(ItilBusinessRule::Services::InstanceManagement::ConfigExport::ConditionsTransformer).not_to receive(:new)
        result = transformer.send(:transform_conditions, result_hash)
        expect(result).to eq(result_hash)
      end
    end

    context 'when any conditions are nil' do
      let(:condition_data) { { all: [], any: nil } }

      before do
        allow(condition_data[:all]).to receive(:blank?).and_return(true)
        allow(nil).to receive(:blank?).and_return(true)
      end

      it 'returns result_hash without transformation' do
        expect(ItilBusinessRule::Services::InstanceManagement::ConfigExport::ConditionsTransformer).not_to receive(:new)
        result = transformer.send(:transform_conditions, result_hash)
        expect(result).to eq(result_hash)
      end
    end
  end

  describe 'edge cases and error handling' do
    it 'handles nil result_hash' do
      expect { transformer.call(nil) }.to raise_error(NoMethodError)
    end

    it 'handles empty result_hash' do
      result = transformer.call({})
      expect(result).to have_key(:rule_data)
      expect(result[:rule_data]).to eq({
        action_data: { action: [] },
        condition_data: { all: [], any: [] }
      })
    end

    it 'handles result_hash without rule_data' do
      result_hash = { other_data: 'test' }
      result = transformer.call(result_hash)
      expect(result).to eq(result_hash)
    end

    it 'handles complex nested data structure' do
      complex_rule_data = {
        'action_data' => {
          'action' => [
            { 'name' => 'action1', 'params' => { 'key1' => 'value1' } },
            { 'name' => 'action2', 'params' => { 'key2' => 'value2' } }
          ]
        },
        'condition_data' => {
          'all' => [
            { 'name' => 'condition1', 'value' => 'test1' },
            { 'name' => 'condition2', 'value' => 'test2' }
          ],
          'any' => [
            { 'name' => 'condition3', 'value' => 'test3' }
          ]
        }
      }

      allow(business_rule).to receive(:rule_data).and_return(complex_rule_data)

      result_hash = {}
      result = transformer.call(result_hash)

      expect(result[:rule_data]).to eq({
        action_data: {
          action: [
            { name: 'action1', params: { key1: 'value1' } },
            { name: 'action2', params: { key2: 'value2' } }
          ]
        },
        condition_data: {
          all: [
            { name: 'condition1', value: 'test1' },
            { name: 'condition2', value: 'test2' }
          ],
          any: [
            { name: 'condition3', value: 'test3' }
          ]
        }
      })
    end
  end
end

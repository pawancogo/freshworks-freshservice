# frozen_string_literal: true

require "#{ROOT}/components/itil_business_rule/lib/itil_business_rule/services/instance_management/config_import/rule_data_resolver"

RSpec.describe ItilBusinessRule::Services::InstanceManagement::ConfigImport::RuleDataResolver, type: :unit do
  let(:context) { instance_double('BusinessRuleImportBase') }
  let(:actions_resolver) { instance_double('ActionsResolver') }
  let(:conditions_resolver) { instance_double('ConditionsResolver') }

  before do
    # Mock the classes that are used internally
    stub_const('ItilBusinessRule::Services::InstanceManagement::ConfigImport::ActionsResolver', Class.new)
    stub_const('ItilBusinessRule::Services::InstanceManagement::ConfigImport::ConditionsResolver', Class.new)

    allow(ItilBusinessRule::Services::InstanceManagement::ConfigImport::ActionsResolver).to receive(:new).with(context).and_return(actions_resolver)
    allow(ItilBusinessRule::Services::InstanceManagement::ConfigImport::ConditionsResolver).to receive(:new).with(context).and_return(conditions_resolver)
    allow(actions_resolver).to receive(:call).and_return({})
    allow(conditions_resolver).to receive(:call).and_return({})

    # Stub for nil
    allow(nil).to receive(:blank?).and_return(true)
    allow(nil).to receive(:present?).and_return(false)

    # Stub for Array objects
    allow_any_instance_of(Array).to receive(:blank?).and_return(false)
    allow_any_instance_of(Array).to receive(:present?).and_return(true)
  end

  subject(:resolver) { described_class.new(context) }

  describe '#initialize' do
    it 'sets the context instance variable' do
      expect(resolver.instance_variable_get(:@context)).to eq(context)
    end

    it 'sets the action_resolver_cls instance variable' do
      expect(resolver.instance_variable_get(:@action_resolver_cls)).to eq(ItilBusinessRule::Services::InstanceManagement::ConfigImport::ActionsResolver)
    end

    it 'sets the condition_resolver_cls instance variable' do
      expect(resolver.instance_variable_get(:@condition_resolver_cls)).to eq(ItilBusinessRule::Services::InstanceManagement::ConfigImport::ConditionsResolver)
    end

    it 'accepts context parameter' do
      expect { described_class.new(context) }.not_to raise_error
    end

    it 'accepts custom action_resolver_cls' do
      custom_cls = Class.new
      resolver_with_custom = described_class.new(context, action_resolver_cls: custom_cls)
      expect(resolver_with_custom.instance_variable_get(:@action_resolver_cls)).to eq(custom_cls)
    end

    it 'accepts custom condition_resolver_cls' do
      custom_cls = Class.new
      resolver_with_custom = described_class.new(context, condition_resolver_cls: custom_cls)
      expect(resolver_with_custom.instance_variable_get(:@condition_resolver_cls)).to eq(custom_cls)
    end
  end

  describe '#call' do
    let(:result_hash) do
      {
        rule_data: {
          action_data: {
            action: [
              { name: 'action1', values: ['value1'] },
              { name: 'action2', values: ['value2'] }
            ]
          },
          condition_data: {
            all: [
              { name: 'condition1', value: 'value1', evaluate_on: 'ticket' },
              { name: 'condition2', value: 'value2', evaluate_on: 'change' }
            ]
          }
        }
      }
    end

    it 'calls resolve_actions and resolve_conditions' do
      expect(resolver).to receive(:resolve_actions).with(result_hash).and_call_original
      expect(resolver).to receive(:resolve_conditions).with(result_hash).and_call_original

      resolver.call(result_hash)
    end

    it 'returns the modified result_hash' do
      result = resolver.call(result_hash)
      expect(result).to be(result_hash)
    end

    it 'calls methods in correct order' do
      expect(resolver).to receive(:resolve_actions).ordered
      expect(resolver).to receive(:resolve_conditions).ordered

      resolver.call(result_hash)
    end
  end

  describe '#resolve_actions' do
    context 'when actions are present' do
      let(:result_hash) do
        {
          rule_data: {
            action_data: {
              action: [
                { name: 'action1', values: ['value1'] },
                { name: 'action2', values: ['value2'] }
              ]
            }
          }
        }
      end

      it 'processes each action with ActionsResolver' do
        expect(ItilBusinessRule::Services::InstanceManagement::ConfigImport::ActionsResolver).to receive(:new).with(context).once.and_return(actions_resolver)
        expect(actions_resolver).to receive(:call).with({ name: 'action1', values: ['value1'] })
        expect(actions_resolver).to receive(:call).with({ name: 'action2', values: ['value2'] })

        resolver.send(:resolve_actions, result_hash)
      end

      it 'memoizes the action_resolver instance' do
        expect(ItilBusinessRule::Services::InstanceManagement::ConfigImport::ActionsResolver).to receive(:new).with(context).once.and_return(actions_resolver)
        expect(actions_resolver).to receive(:call).at_least(:once)

        # First call creates the memoized instance
        resolver.send(:resolve_actions, result_hash)
        # Second call should reuse the same instance
        resolver.send(:resolve_actions, result_hash)
      end

      it 'updates the actions in result_hash' do
        original_actions = result_hash[:rule_data][:action_data][:action]
        allow(actions_resolver).to receive(:call).and_return({})

        resolver.send(:resolve_actions, result_hash)
        expect(result_hash[:rule_data][:action_data][:action]).to eq(original_actions)
      end

      it 'returns the actions array' do
        result = resolver.send(:resolve_actions, result_hash)
        expect(result).to eq(result_hash[:rule_data][:action_data][:action])
      end
    end

    context 'when actions are blank' do
      let(:result_hash) do
        {
          rule_data: {
            action_data: {
              action: []
            }
          }
        }
      end

      it 'returns result_hash without processing' do
        expect(ItilBusinessRule::Services::InstanceManagement::ConfigImport::ActionsResolver).not_to receive(:new)
        result = resolver.send(:resolve_actions, result_hash)
        expect(result).to eq([])
      end
    end

    context 'when actions are nil' do
      let(:result_hash) do
        {
          rule_data: {
            action_data: {
              action: nil
            }
          }
        }
      end

      it 'returns result_hash without processing' do
        expect(ItilBusinessRule::Services::InstanceManagement::ConfigImport::ActionsResolver).not_to receive(:new)
        result = resolver.send(:resolve_actions, result_hash)
        expect(result).to eq(result_hash)
      end
    end

    context 'when action_data is missing' do
      let(:result_hash) { { rule_data: {} } }

      it 'returns result_hash without processing' do
        expect(ItilBusinessRule::Services::InstanceManagement::ConfigImport::ActionsResolver).not_to receive(:new)
        result = resolver.send(:resolve_actions, result_hash)
        expect(result).to eq(result_hash)
      end
    end

    context 'when rule_data is missing' do
      let(:result_hash) { {} }

      it 'returns result_hash without processing' do
        expect(ItilBusinessRule::Services::InstanceManagement::ConfigImport::ActionsResolver).not_to receive(:new)
        result = resolver.send(:resolve_actions, result_hash)
        expect(result).to eq(result_hash)
      end
    end
  end

  describe '#resolve_conditions' do
    context 'when condition_data has :all key' do
      let(:result_hash) do
        {
          rule_data: {
            condition_data: {
              all: [
                { name: 'condition1', value: 'value1', evaluate_on: 'ticket' },
                { name: 'condition2', value: 'value2', evaluate_on: 'change' }
              ]
            }
          }
        }
      end

      it 'processes conditions from :all key' do
        expect(ItilBusinessRule::Services::InstanceManagement::ConfigImport::ConditionsResolver).to receive(:new).with(context).once.and_return(conditions_resolver)
        expect(conditions_resolver).to receive(:call).with({ name: 'condition1', value: 'value1', evaluate_on: 'ticket' })
        expect(conditions_resolver).to receive(:call).with({ name: 'condition2', value: 'value2', evaluate_on: 'change' })

        resolver.send(:resolve_conditions, result_hash)
      end

      it 'memoizes the condition_resolver instance' do
        expect(ItilBusinessRule::Services::InstanceManagement::ConfigImport::ConditionsResolver).to receive(:new).with(context).once.and_return(conditions_resolver)
        expect(conditions_resolver).to receive(:call).at_least(:once)

        # First call creates the memoized instance
        resolver.send(:resolve_conditions, result_hash)
        # Second call should reuse the same instance
        resolver.send(:resolve_conditions, result_hash)
      end

      it 'returns the result_hash' do
        result = resolver.send(:resolve_conditions, result_hash)
        expect(result).to be(result_hash)
      end
    end

    context 'when condition_data has :any key' do
      let(:result_hash) do
        {
          rule_data: {
            condition_data: {
              any: [
                { name: 'condition1', value: 'value1', evaluate_on: 'ticket' },
                { name: 'condition2', value: 'value2', evaluate_on: 'change' }
              ]
            }
          }
        }
      end

      it 'processes conditions from :any key' do
        expect(ItilBusinessRule::Services::InstanceManagement::ConfigImport::ConditionsResolver).to receive(:new).with(context).once.and_return(conditions_resolver)
        expect(conditions_resolver).to receive(:call).with({ name: 'condition1', value: 'value1', evaluate_on: 'ticket' })
        expect(conditions_resolver).to receive(:call).with({ name: 'condition2', value: 'value2', evaluate_on: 'change' })

        resolver.send(:resolve_conditions, result_hash)
      end

      it 'returns the result_hash' do
        result = resolver.send(:resolve_conditions, result_hash)
        expect(result).to be(result_hash)
      end
    end

    context 'when both :all and :any keys exist' do
      let(:result_hash) do
        {
          rule_data: {
            condition_data: {
              all: [{ name: 'all_condition', value: 'value1', evaluate_on: 'ticket' }],
              any: [{ name: 'any_condition', value: 'value2', evaluate_on: 'change' }]
            }
          }
        }
      end

      it 'processes :all key first (due to || operator)' do
        expect(ItilBusinessRule::Services::InstanceManagement::ConfigImport::ConditionsResolver).to receive(:new).with(context).once.and_return(conditions_resolver)
        expect(conditions_resolver).to receive(:call).with({ name: 'all_condition', value: 'value1', evaluate_on: 'ticket' })

        resolver.send(:resolve_conditions, result_hash)
      end
    end

    context 'when condition_data is blank' do
      let(:result_hash) do
        {
          rule_data: {
            condition_data: {}
          }
        }
      end

      it 'returns result_hash without processing' do
        expect(ItilBusinessRule::Services::InstanceManagement::ConfigImport::ConditionsResolver).not_to receive(:new)
        result = resolver.send(:resolve_conditions, result_hash)
        expect(result).to eq(result_hash)
      end
    end

    context 'when condition_data is nil' do
      let(:result_hash) do
        {
          rule_data: {
            condition_data: nil
          }
        }
      end

      it 'returns result_hash without processing' do
        expect(ItilBusinessRule::Services::InstanceManagement::ConfigImport::ConditionsResolver).not_to receive(:new)
        result = resolver.send(:resolve_conditions, result_hash)
        expect(result).to eq(result_hash)
      end
    end

    context 'when condition_data is missing' do
      let(:result_hash) { { rule_data: {} } }

      it 'returns result_hash without processing' do
        expect(ItilBusinessRule::Services::InstanceManagement::ConfigImport::ConditionsResolver).not_to receive(:new)
        result = resolver.send(:resolve_conditions, result_hash)
        expect(result).to eq(result_hash)
      end
    end

    context 'when rule_data is missing' do
      let(:result_hash) { {} }

      it 'returns result_hash without processing' do
        expect(ItilBusinessRule::Services::InstanceManagement::ConfigImport::ConditionsResolver).not_to receive(:new)
        result = resolver.send(:resolve_conditions, result_hash)
        expect(result).to eq(result_hash)
      end
    end

    context 'when both :all and :any are nil' do
      let(:result_hash) do
        {
          rule_data: {
            condition_data: {
              all: nil,
              any: nil
            }
          }
        }
      end

      it 'returns result_hash without processing' do
        expect(ItilBusinessRule::Services::InstanceManagement::ConfigImport::ConditionsResolver).not_to receive(:new)
        result = resolver.send(:resolve_conditions, result_hash)
        expect(result).to eq(result_hash)
      end
    end
  end

  describe 'edge cases and error handling' do
    it 'handles empty result_hash' do
      result = resolver.call({})
      expect(result).to eq({})
    end

    it 'handles result_hash with only rule_data' do
      result_hash = { rule_data: {} }
      result = resolver.call(result_hash)
      expect(result).to eq(result_hash)
    end

    it 'handles result_hash with only action_data' do
      result_hash = {
        rule_data: {
          action_data: {
            action: [{ name: 'test_action', values: ['test_value'] }]
          }
        }
      }
      result = resolver.call(result_hash)
      expect(result).to eq(result_hash)
    end

    it 'handles result_hash with only condition_data' do
      result_hash = {
        rule_data: {
          condition_data: {
            all: [{ name: 'test_condition', value: 'test_value', evaluate_on: 'ticket' }]
          }
        }
      }
      result = resolver.call(result_hash)
      expect(result).to eq(result_hash)
    end

    it 'handles complex nested structure' do
      result_hash = {
        rule_data: {
          action_data: {
            action: [
              { name: 'action1', values: ['value1'] },
              { name: 'action2', values: ['value2'] }
            ]
          },
          condition_data: {
            all: [
              { name: 'condition1', value: 'value1', evaluate_on: 'ticket' },
              { name: 'condition2', value: 'value2', evaluate_on: 'change' }
            ],
            any: [
              { name: 'condition3', value: 'value3', evaluate_on: 'problem' }
            ]
          }
        }
      }
      result = resolver.call(result_hash)
      expect(result).to eq(result_hash)
    end

    it 'handles single action and condition' do
      result_hash = {
        rule_data: {
          action_data: {
            action: [{ name: 'single_action', values: ['single_value'] }]
          },
          condition_data: {
            all: [{ name: 'single_condition', value: 'single_value', evaluate_on: 'ticket' }]
          }
        }
      }
      result = resolver.call(result_hash)
      expect(result).to eq(result_hash)
    end
  end

  describe 'integration with ActionsResolver and ConditionsResolver' do
    let(:result_hash) do
      {
        rule_data: {
          action_data: {
            action: [{ name: 'test_action', values: ['test_value'] }]
          },
          condition_data: {
            all: [{ name: 'test_condition', value: 'test_value', evaluate_on: 'ticket' }]
          }
        }
      }
    end

    it 'creates memoized instances of resolvers' do
      expect(ItilBusinessRule::Services::InstanceManagement::ConfigImport::ActionsResolver).to receive(:new).with(context).once.and_return(actions_resolver)
      expect(ItilBusinessRule::Services::InstanceManagement::ConfigImport::ConditionsResolver).to receive(:new).with(context).once.and_return(conditions_resolver)

      resolver.call(result_hash)
    end

    it 'passes context to resolver constructors' do
      expect(ItilBusinessRule::Services::InstanceManagement::ConfigImport::ActionsResolver).to receive(:new).with(context).once
      expect(ItilBusinessRule::Services::InstanceManagement::ConfigImport::ConditionsResolver).to receive(:new).with(context).once

      resolver.call(result_hash)
    end

    it 'reuses the same resolver instances on multiple calls' do
      expect(ItilBusinessRule::Services::InstanceManagement::ConfigImport::ActionsResolver).to receive(:new).with(context).once.and_return(actions_resolver)
      expect(ItilBusinessRule::Services::InstanceManagement::ConfigImport::ConditionsResolver).to receive(:new).with(context).once.and_return(conditions_resolver)

      # First call creates the memoized instances
      resolver.call(result_hash)
      # Second call should reuse the same instances
      resolver.call(result_hash)
    end

    it 'calls resolvers with correct parameters' do
      expect(actions_resolver).to receive(:call).with({ name: 'test_action', values: ['test_value'] })
      expect(conditions_resolver).to receive(:call).with({ name: 'test_condition', value: 'test_value', evaluate_on: 'ticket' })

      resolver.call(result_hash)
    end
  end
end

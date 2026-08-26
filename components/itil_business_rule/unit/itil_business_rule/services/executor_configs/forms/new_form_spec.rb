# frozen_string_literal: true

# Stub Base class before requiring new_form (since NewForm inherits from Base)
unless defined?(ItilBusinessRule::Services::ExecutorConfigs::Forms::Base)
  module ItilBusinessRule
    module Services
      module ExecutorConfigs
        module Forms
          class Base
            def initialize(params:, field_handler_factory: nil, current_workspace: nil)
            end
          end
        end
      end
    end
  end
end

require "#{ROOT}/components/itil_business_rule/lib/itil_business_rule/services/executor_configs/forms/new_form"

RSpec.describe ItilBusinessRule::Services::ExecutorConfigs::Forms::NewForm, type: :unit do
  let(:params) do
    {
      module_type: :problem,
      module_id: 123,
      form_type: :new_form,
      user_type: :agent
    }
  end

  let(:current_workspace) { double('Workspace', display_id: 1) }
  let(:field_handler_factory) { class_double('ItilBusinessRule::Services::ExecutorConfigs::CustomFieldHandlerFactory') }
  let(:field_handler) { instance_double('ItilBusinessRule::Services::ExecutorConfigs::CustomFieldHandler::Problem') }
  let(:business_rules_relation) { double('BusinessRulesRelation') }
  let(:filtered_rules) { double('FilteredRules') }
  let(:ordered_rules) { double('OrderedRules') }

  let(:mock_rules) do
    [
      {
        'id' => 1,
        'name' => 'New Form Rule 1',
        'condition_data' => { 'all' => [{ 'name' => 'priority', 'operator' => 'is', 'value' => ['High'] }] },
        'action_data' => { 'action' => [{ 'property' => 'status', 'value' => 'Open' }] }
      },
      {
        'id' => 2,
        'name' => 'New Form Rule 2',
        'condition_data' => { 'any' => [{ 'name' => 'category', 'operator' => 'is', 'value' => ['IT'] }] },
        'action_data' => { 'action' => [{ 'property' => 'department', 'value' => 'IT Support' }] }
      }
    ]
  end

  let(:processed_rules) { mock_rules }
  let(:rules_with_custom_fields) do
    mock_rules.map do |rule|
      rule.merge('custom_fields_processed' => true)
    end
  end

  before do
    stub_const('ItilBusinessRule::Constants::MODULE_TYPE', { problem: 3 })
    stub_const('ItilBusinessRule::Constants::FORM_TYPE', { new_form: 1, both: 3 })
    stub_const('ItilBusinessRule::Constants::USER_TYPE', { agent: 1, both: 3 })
    stub_const('ItilBusinessRule::Constants::RULE_FILTER', { client_side: [1, 3] })

    # Stub Workspace class
    stub_const('Workspace', Class.new) unless defined?(Workspace)

    # Stub ItilBusinessRule classes
    stub_const('ItilBusinessRule::ConfigBlueprint', Class.new do
      def self.render_as_json(*args, **kwargs); end
    end)
    stub_const('ItilBusinessRule::Services::ExecutorConfigs::RulesProcessor', class_double('ItilBusinessRule::Services::ExecutorConfigs::RulesProcessor').as_stubbed_const)

    allow(field_handler_factory).to receive(:build).and_return(field_handler)
    allow(current_workspace).to receive(:business_rules).and_return(business_rules_relation)
    allow(business_rules_relation).to receive(:by_status).with(:active).and_return(business_rules_relation)
    allow(business_rules_relation).to receive(:where).and_return(filtered_rules)
    allow(Workspace).to receive(:ws_execution_rules_order).and_return(ordered_rules)

    # Mock Blueprint rendering
    allow(ItilBusinessRule::ConfigBlueprint).to receive(:render_as_json)
      .with(ordered_rules, view: :public_api_show)
      .and_return(mock_rules)

    # Mock RulesProcessor
    rules_processor = instance_double('ItilBusinessRule::Services::ExecutorConfigs::RulesProcessor')
    allow(ItilBusinessRule::Services::ExecutorConfigs::RulesProcessor)
      .to receive(:new).with(rules_list: mock_rules).and_return(rules_processor)
    allow(rules_processor).to receive(:process_rules).and_return(processed_rules)

    # Mock field handler
    allow(field_handler).to receive(:handle_custom_fields).with(processed_rules).and_return(rules_with_custom_fields)
  end

  subject(:new_form) do
    described_class.new(
      params: params,
      field_handler_factory: field_handler_factory,
      current_workspace: current_workspace
    )
  end

  before do
    allow_any_instance_of(described_class).to receive(:load_rules).and_return(processed_rules)
    allow_any_instance_of(described_class).to receive(:field_handler).and_return(field_handler)
  end

  describe 'inheritance' do
    it 'inherits from Base class' do
      expect(described_class.superclass).to eq(ItilBusinessRule::Services::ExecutorConfigs::Forms::Base)
    end
  end

  describe '#executor_configs_as_json' do
    it 'calls load_rules and field_handler.handle_custom_fields in sequence' do
      expect(new_form).to receive(:load_rules).and_return(processed_rules).ordered
      expect(field_handler).to receive(:handle_custom_fields).with(processed_rules).and_return(rules_with_custom_fields).ordered

      result = new_form.executor_configs_as_json

      expect(result).to eq(processed_rules)
    end

    it 'returns the rules after processing' do
      result = new_form.executor_configs_as_json

      expect(result).to eq(processed_rules)
      expect(field_handler).to have_received(:handle_custom_fields).with(processed_rules)
    end
  end

  describe 'error handling' do
    context 'when handle_custom_fields fails' do
      before do
        allow(field_handler).to receive(:handle_custom_fields)
          .and_raise(StandardError, 'Custom field processing failed')
      end

      it 'propagates errors from field handler' do
        expect { new_form.executor_configs_as_json }
          .to raise_error(StandardError, 'Custom field processing failed')
      end
    end

    context 'when field handler is nil' do
      before do
        allow_any_instance_of(described_class).to receive(:field_handler).and_return(nil)
      end

      it 'raises error when trying to call handle_custom_fields' do
        expect { new_form.executor_configs_as_json }
          .to raise_error(NoMethodError, /undefined method.*handle_custom_fields.*for nil/)
      end
    end
  end

  describe 'empty rules handling' do
    context 'when no rules are found' do
      let(:empty_rules) { [] }

      before do
        allow_any_instance_of(described_class).to receive(:load_rules).and_return(empty_rules)
        allow(field_handler).to receive(:handle_custom_fields).with(empty_rules).and_return(empty_rules)
      end

      it 'handles empty rules gracefully' do
        result = new_form.executor_configs_as_json

        expect(field_handler).to have_received(:handle_custom_fields).with(empty_rules)
        expect(result).to eq(empty_rules)
        expect(result).to be_empty
      end
    end
  end
end

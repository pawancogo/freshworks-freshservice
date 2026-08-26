# frozen_string_literal: true

# Stub Base class before requiring edit_form (since EditForm inherits from Base)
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

require "#{ROOT}/components/itil_business_rule/lib/itil_business_rule/services/executor_configs/forms/edit_form"

RSpec.describe ItilBusinessRule::Services::ExecutorConfigs::Forms::EditForm, type: :unit do
  let(:params) do
    {
      module_type: :problem,
      module_id: 123,
      form_type: :edit_form,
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
        'name' => 'Edit Form Rule 1',
        'condition_data' => { 'all' => [{ 'name' => 'status', 'operator' => 'is', 'value' => ['Open'] }] },
        'action_data' => {
          'action' => [
            { 'property' => 'show', 'field' => 'priority' },
            { 'property' => 'hide', 'field' => 'category' },
            { 'property' => 'set_value', 'field' => 'urgency', 'value' => 'High' }
          ]
        }
      },
      {
        'id' => 2,
        'name' => 'Edit Form Rule 2',
        'condition_data' => { 'any' => [{ 'name' => 'priority', 'operator' => 'is', 'value' => ['Low'] }] },
        'action_data' => {
          'action' => [
            { 'property' => 'show', 'field' => 'description' },
            { 'property' => 'require', 'field' => 'requestor' }
          ]
        }
      }
    ]
  end

  let(:processed_rules) { mock_rules }
  let(:rules_with_custom_fields) { mock_rules }

  before do
    stub_const('ItilBusinessRule::Constants::MODULE_TYPE', { problem: 3 })
    stub_const('ItilBusinessRule::Constants::FORM_TYPE', { edit_form: 2, both: 3 })
    stub_const('ItilBusinessRule::Constants::USER_TYPE', { agent: 1, both: 3 })
    stub_const('ItilBusinessRule::Constants::RULE_FILTER', { client_side: [1, 3] })

    stub_const('Workspace', Class.new) unless defined?(Workspace)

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
    allow(field_handler).to receive(:filter_br_actions?).and_return(false)
  end

  subject(:edit_form) do
    described_class.new(
      params: params,
      field_handler_factory: field_handler_factory,
      current_workspace: current_workspace
    )
  end

  before do
    # Stub inherited methods on the instance
    allow_any_instance_of(described_class).to receive(:load_rules).and_return(processed_rules)
    allow_any_instance_of(described_class).to receive(:field_handler).and_return(field_handler)
  end

  describe 'inheritance' do
    it 'inherits from Base class' do
      expect(described_class.superclass).to eq(ItilBusinessRule::Services::ExecutorConfigs::Forms::Base)
    end
  end

  describe 'constants' do
    it 'defines SHOW_HIDE_ACTIONS constant' do
      expect(described_class::SHOW_HIDE_ACTIONS).to eq(%w(show hide))
    end
  end

  describe '#executor_configs_as_json' do
    it 'loads rules, processes them, and handles custom fields' do
      result = edit_form.executor_configs_as_json

      expect(field_handler).to have_received(:handle_custom_fields).with(processed_rules)
      expect(result).to eq(rules_with_custom_fields)
    end

    it 'calls load_rules from parent class' do
      expect(edit_form).to receive(:load_rules).and_return(processed_rules)
      edit_form.executor_configs_as_json
    end

    it 'calls post_process on the loaded rules' do
      expect(edit_form).to receive(:post_process).and_call_original
      edit_form.executor_configs_as_json
    end

    context 'when field handler requires action filtering' do
      before do
        allow(field_handler).to receive(:filter_br_actions?).and_return(true)
      end

      it 'filters actions to only show and hide' do
        result = edit_form.executor_configs_as_json

        # Rule 1 should have only show and hide actions
        rule1_actions = result[0]['action_data']['action']
        expect(rule1_actions.length).to eq(2)
        expect(rule1_actions.map { |a| a['property'] }).to contain_exactly('show', 'hide')

        # Rule 2 should have only show action
        rule2_actions = result[1]['action_data']['action']
        expect(rule2_actions.length).to eq(1)
        expect(rule2_actions.first['property']).to eq('show')
      end

      it 'preserves original action structure for show/hide actions' do
        result = edit_form.executor_configs_as_json

        rule1_show_action = result[0]['action_data']['action'].find { |a| a['property'] == 'show' }
        expect(rule1_show_action['field']).to eq('priority')

        rule1_hide_action = result[0]['action_data']['action'].find { |a| a['property'] == 'hide' }
        expect(rule1_hide_action['field']).to eq('category')
      end
    end

    context 'when field handler does not require action filtering' do
      before do
        allow(field_handler).to receive(:filter_br_actions?).and_return(false)
      end

      it 'does not filter actions' do
        result = edit_form.executor_configs_as_json

        # Rule 1 should have all 3 original actions
        rule1_actions = result[0]['action_data']['action']
        expect(rule1_actions.length).to eq(3)
        expect(rule1_actions.map { |a| a['property'] }).to contain_exactly('show', 'hide', 'set_value')

        # Rule 2 should have all 2 original actions
        rule2_actions = result[1]['action_data']['action']
        expect(rule2_actions.length).to eq(2)
        expect(rule2_actions.map { |a| a['property'] }).to contain_exactly('show', 'require')
      end
    end
  end

  describe 'private methods' do
    describe '#post_process' do
      let(:rules) { mock_rules.dup }

      it 'handles custom fields' do
        edit_form.send(:post_process, rules)

        expect(field_handler).to have_received(:handle_custom_fields).with(rules)
      end

      context 'when action filtering is required' do
        before do
          allow(field_handler).to receive(:filter_br_actions?).and_return(true)
        end

        it 'filters actions after handling custom fields' do
          expect(edit_form).to receive(:filter_actions).with(rules, described_class::SHOW_HIDE_ACTIONS)
          edit_form.send(:post_process, rules)
        end

        it 'calls methods in correct order' do
          expect(field_handler).to receive(:filter_br_actions?).ordered
          expect(field_handler).to receive(:handle_custom_fields).with(rules).ordered
          expect(edit_form).to receive(:filter_actions).with(rules, described_class::SHOW_HIDE_ACTIONS).ordered

          edit_form.send(:post_process, rules)
        end
      end

      context 'when action filtering is not required' do
        before do
          allow(field_handler).to receive(:filter_br_actions?).and_return(false)
        end

        it 'does not call filter_actions' do
          expect(edit_form).not_to receive(:filter_actions)
          edit_form.send(:post_process, rules)
        end
      end
    end

    describe '#filter_actions' do
      let(:rules) { mock_rules.dup }
      let(:action_names) { %w(show hide) }

      it 'filters actions to only include specified action names' do
        edit_form.send(:filter_actions, rules, action_names)

        # Rule 1 should only have show and hide actions
        rule1_actions = rules[0]['action_data']['action']
        expect(rule1_actions.length).to eq(2)
        expect(rule1_actions.map { |a| a['property'] }).to contain_exactly('show', 'hide')

        # Rule 2 should only have show action
        rule2_actions = rules[1]['action_data']['action']
        expect(rule2_actions.length).to eq(1)
        expect(rule2_actions.first['property']).to eq('show')
      end

      it 'preserves action structure for filtered actions' do
        edit_form.send(:filter_actions, rules, action_names)

        rule1_show_action = rules[0]['action_data']['action'].find { |a| a['property'] == 'show' }
        expect(rule1_show_action).to include('field' => 'priority')

        rule1_hide_action = rules[0]['action_data']['action'].find { |a| a['property'] == 'hide' }
        expect(rule1_hide_action).to include('field' => 'category')
      end

      context 'when rule has no action_data' do
        let(:rules_without_actions) do
          [{ 'id' => 3, 'name' => 'Rule without actions', 'condition_data' => {} }]
        end

        it 'skips rules without action_data' do
          expect { edit_form.send(:filter_actions, rules_without_actions, action_names) }
            .not_to raise_error
          expect(rules_without_actions[0]).not_to have_key('action_data')
        end
      end

      context 'when rule has no action array' do
        let(:rules_without_action_array) do
          [{ 'id' => 4, 'name' => 'Rule without action array', 'action_data' => {} }]
        end

        it 'skips rules without action array' do
          expect { edit_form.send(:filter_actions, rules_without_action_array, action_names) }
            .not_to raise_error
          expect(rules_without_action_array[0]['action_data']).not_to have_key('action')
        end
      end

      context 'when action array is nil' do
        let(:rules_with_nil_actions) do
          [{ 'id' => 5, 'name' => 'Rule with nil actions', 'action_data' => { 'action' => nil } }]
        end

        it 'skips rules with nil action array' do
          expect { edit_form.send(:filter_actions, rules_with_nil_actions, action_names) }
            .not_to raise_error
          expect(rules_with_nil_actions[0]['action_data']['action']).to be_nil
        end
      end
    end
  end

  describe 'field handler integration' do
    it 'checks if action filtering is required' do
      edit_form.executor_configs_as_json

      expect(field_handler).to have_received(:filter_br_actions?)
    end

    it 'passes processed rules to field handler' do
      edit_form.executor_configs_as_json

      expect(field_handler).to have_received(:handle_custom_fields).with(processed_rules)
    end
  end

  describe 'error handling' do
    context 'when load_rules fails' do
      before do
        allow_any_instance_of(described_class).to receive(:load_rules)
          .and_raise(StandardError, 'Blueprint rendering failed')
      end

      it 'propagates errors from load_rules' do
        expect { edit_form.executor_configs_as_json }
          .to raise_error(StandardError, 'Blueprint rendering failed')
      end
    end

    context 'when post_process fails' do
      before do
        allow(field_handler).to receive(:handle_custom_fields)
          .and_raise(StandardError, 'Custom field processing failed')
      end

      it 'propagates errors from post_process' do
        expect { edit_form.executor_configs_as_json }
          .to raise_error(StandardError, 'Custom field processing failed')
      end
    end

    context 'when filter_br_actions? fails' do
      before do
        allow(field_handler).to receive(:filter_br_actions?)
          .and_raise(StandardError, 'Filter check failed')
      end

      it 'propagates errors from filter_br_actions? check' do
        expect { edit_form.executor_configs_as_json }
          .to raise_error(StandardError, 'Filter check failed')
      end
    end
  end

  describe 'different scenarios' do
    context 'with empty rules' do
      let(:empty_rules) { [] }

      before do
        rules_processor = instance_double('ItilBusinessRule::Services::ExecutorConfigs::RulesProcessor')
        allow(ItilBusinessRule::Services::ExecutorConfigs::RulesProcessor)
          .to receive(:new).and_return(rules_processor)
        allow(rules_processor).to receive(:process_rules).and_return(empty_rules)
        allow(field_handler).to receive(:handle_custom_fields).with(empty_rules).and_return(empty_rules)
        allow_any_instance_of(described_class).to receive(:load_rules).and_return(empty_rules)
      end

      it 'handles empty rules gracefully' do
        result = edit_form.executor_configs_as_json

        expect(field_handler).to have_received(:handle_custom_fields).with(empty_rules)
        expect(result).to eq(empty_rules)
        expect(result).to be_empty
      end
    end

    context 'with rules that have no actions to filter' do
      let(:rules_without_show_hide) do
        [
          {
            'id' => 1,
            'name' => 'Rule without show/hide',
            'action_data' => {
              'action' => [
                { 'property' => 'set_value', 'field' => 'priority', 'value' => 'High' },
                { 'property' => 'require', 'field' => 'description' }
              ]
            }
          }
        ]
      end

      before do
        rules_processor = instance_double('ItilBusinessRule::Services::ExecutorConfigs::RulesProcessor')
        allow(ItilBusinessRule::Services::ExecutorConfigs::RulesProcessor)
          .to receive(:new).and_return(rules_processor)
        allow(rules_processor).to receive(:process_rules).and_return(rules_without_show_hide)
        allow(field_handler).to receive(:handle_custom_fields).and_return(rules_without_show_hide)
        allow(field_handler).to receive(:filter_br_actions?).and_return(true)
        allow_any_instance_of(described_class).to receive(:load_rules).and_return(rules_without_show_hide)
      end

      it 'removes all actions when none match filter criteria' do
        result = edit_form.executor_configs_as_json

        expect(result[0]['action_data']['action']).to be_empty
      end
    end
  end
end

# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ItilBusinessRule::Executor::ConditionEvaluator::Base, type: :service do
  let(:current_state) { { status: 1, priority: 2 } }
  let(:field_states) { { status: { mandatory: false }, priority: { mandatory: false } } }
  let(:user_states) { { current_user: { id: 1 } } }
  let(:options) { { form_type: :edit_form } }

  describe '#initialize' do
    it 'sets all attributes correctly' do
      evaluator = described_class.new(current_state, field_states, user_states, options)

      expect(evaluator.current_state).to eq(current_state)
      expect(evaluator.field_states).to eq(field_states)
      expect(evaluator.instance_variable_get(:@user_states)).to eq(user_states)
      expect(evaluator.options).to eq(options)
    end
  end

  describe '#run_rules' do
    let(:evaluator) { described_class.new(current_state, field_states, user_states, options) }

    it 'processes rules when condition is true' do
      rule = {
        condition: { 'all' => [] },
        action: { 'action' => [] },
        validation: true,
        reverse: false
      }

      allow(evaluator).to receive(:process_condition_block).and_return(true)
      allow(evaluator).to receive(:process_action_block).and_return(true)

      evaluator.run_rules([rule])

      expect(evaluator).to have_received(:process_action_block).with(rule)
    end

    it 'processes reversal when condition is false and rule is reversible' do
      rule = {
        condition: { 'all' => [] },
        action: { 'action' => [] },
        validation: false,
        reverse: true
      }

      allow(evaluator).to receive(:process_condition_block).and_return(false)
      allow(evaluator).to receive(:process_actions).and_return(true)

      evaluator.run_rules([rule])

      expect(evaluator).to have_received(:process_actions).with(rule[:action]['action'], true)
    end

    it 'does not process reversal when validation is true' do
      rule = {
        condition: { 'all' => [] },
        action: { 'action' => [] },
        validation: true,
        reverse: true
      }

      allow(evaluator).to receive(:process_condition_block).and_return(false)
      allow(evaluator).to receive(:process_actions).and_return(true)

      evaluator.run_rules([rule])

      expect(evaluator).not_to have_received(:process_actions)
    end

    it 'pushes __validation_errors when condition met and rule is validation (covers process_action_block validation branch)' do
      states = field_states.dup
      evaluator_with_states = described_class.new(current_state, states, user_states, options)
      rule = {
        condition: { 'all' => [] },
        action: { 'action' => [{ 'name' => ['description_html'], 'property' => 'mandate' }] },
        validation: true,
        reverse: false
      }

      evaluator_with_states.run_rules([rule])

      expect(states[:__validation_errors]).to be_present
      expect(states[:__validation_errors].first[:field_display_name]).to eq('description_html')
    end
  end

  describe '#process_action_block' do
    let(:evaluator) { described_class.new(current_state, field_states.dup, user_states, options) }

    context 'when rule is a validation rule' do
      it 'pushes validation error to __validation_errors with correct structure (covers line 44)' do
        rule = {
          action: { 'action' => [{ 'name' => ['description_html'], 'property' => 'mandate' }] },
          validation: true
        }

        evaluator.send(:process_action_block, rule)

        expect(evaluator.field_states[:__validation_errors]).to eq([
          { error_type: :validation, field_display_name: 'description_html', field_label: nil, disabled_br_action: false }
        ])
      end

      it 'escapes single quotes in field_display_name' do
        rule = {
          condition: { 'all' => [] },
          action: { 'action' => [{ 'name' => ['custom \'message\''], 'property' => 'message' }] },
          validation: true
        }

        evaluator.send(:process_action_block, rule)

        expect(evaluator.field_states[:__validation_errors].first[:field_display_name]).to eq('custom &#39;message&#39;')
      end
    end

    context 'when rule is not a validation rule' do
      it 'calls process_actions with action block' do
        rule = {
          condition: { 'all' => [] },
          action: { 'action' => [{ 'name' => ['description_html'], 'property' => 'mandate' }] },
          validation: false
        }

        allow(evaluator).to receive(:process_actions)

        evaluator.send(:process_action_block, rule)

        expect(evaluator).to have_received(:process_actions).with(rule[:action]['action'])
      end
    end
  end

  describe '#process_condition_block' do
    let(:evaluator) { described_class.new(current_state, field_states, user_states, options) }

    it 'returns true when no conditions' do
      rule = { condition: {} }

      result = evaluator.send(:process_condition_block, rule)

      expect(result).to be true
    end

    it 'uses Va::HashBasedNestedConditionEvaluator' do
      rule = { condition: { 'all' => [{ name: 'status', operator: 'is', value: 1 }] } }
      nested_evaluator = double('Va::HashBasedNestedConditionEvaluator')

      allow(Va::HashBasedNestedConditionEvaluator).to receive(:new).and_return(nested_evaluator)
      allow(nested_evaluator).to receive(:process_block).and_return(true)

      result = evaluator.send(:process_condition_block, rule)

      expect(result).to be true
    end

    it 'uses Va::HashBasedNestedConditionEvaluator with conditions' do
      rule = { condition: { 'all' => [{ name: 'status', operator: 'is', value: 1 }] } }
      nested_evaluator = double('Va::HashBasedNestedConditionEvaluator')

      allow(Va::HashBasedNestedConditionEvaluator).to receive(:new).and_return(nested_evaluator)
      allow(nested_evaluator).to receive(:process_block).and_return(true)

      result = evaluator.send(:process_condition_block, rule)

      expect(nested_evaluator).to have_received(:process_block)
      expect(result).to be true
    end
  end

  describe '#validation_error_entry' do
    let(:evaluator) { described_class.new(current_state, field_states.dup, user_states, options) }

    it 'returns validation error hash with escaped field_display_name' do
      action_block = [{ 'name' => ['cf_foo'], 'property' => 'mandate' }]
      result = evaluator.send(:validation_error_entry, action_block)

      expect(result).to eq(
        error_type: :validation,
        field_display_name: 'cf_foo',
        field_label: nil,
        disabled_br_action: false
      )
    end

    it 'escapes single quotes in field_display_name' do
      action_block = [{ 'name' => ["custom 'message'"], 'property' => 'mandate' }]
      result = evaluator.send(:validation_error_entry, action_block)

      expect(result[:field_display_name]).to eq('custom &#39;message&#39;')
    end

    it 'handles nil or empty action_block (covers else branch of action_block&.dig)' do
      result = evaluator.send(:validation_error_entry, nil)

      expect(result[:field_display_name]).to eq('')
      expect(result[:error_type]).to eq(:validation)
    end

    it 'handles action_block with missing name key' do
      action_block = [{ 'property' => 'mandate' }]
      result = evaluator.send(:validation_error_entry, action_block)

      expect(result[:field_display_name]).to eq('')
    end
  end

  describe '#get_conditions' do
    let(:evaluator) { described_class.new(current_state, field_states, user_states, options) }

    it 'extracts all conditions' do
      rule = { condition: { 'all' => [{ name: 'status', operator: 'is', value: 1 }] } }

      any_or_all, condition_list = evaluator.send(:get_conditions, rule)

      expect(any_or_all).to eq('all')
      expect(condition_list).to be_an(Array)
    end

    it 'extracts any conditions' do
      rule = { condition: { 'any' => [{ name: 'priority', operator: 'is', value: 2 }] } }

      any_or_all, condition_list = evaluator.send(:get_conditions, rule)

      expect(any_or_all).to eq('any')
      expect(condition_list).to be_an(Array)
    end
  end

  describe '#process_actions' do
    let(:evaluator) { described_class.new(current_state, field_states, user_states, options) }

    it 'skips fields that should be skipped' do
      test_field_states = { 'field1' => {}, 'field2' => {} }
      evaluator.instance_variable_set(:@field_states, test_field_states)

      allow(evaluator).to receive(:skip_field?).and_return(true).once

      action = [{ 'name' => ['field1'], 'property' => 'enable' }]

      evaluator.send(:process_actions, action, false)

      expect(test_field_states['field1'][:editable]).to be_nil
    end

    it 'processes fields when skip_field returns false' do
      test_field_states = { 'field1' => {} }
      evaluator.instance_variable_set(:@field_states, test_field_states)

      allow(evaluator).to receive(:skip_field?).and_return(false)

      action = [{ 'name' => ['field1'], 'property' => 'enable' }]

      evaluator.send(:process_actions, action, false)

      expect(test_field_states['field1'][:editable]).to be true
    end

    context 'when action is move_workspace' do
      let(:options_with_move) { { form_type: :edit_form, current_action: :move_workspace } }
      let(:evaluator) { described_class.new(current_state, field_states, user_states, options_with_move) }

      before do
        stub_const('Itil::ApiProblemConstants::MOVE_WS_ACTIONS', [:move_workspace, :move_ws])
        stub_const('BusinessRules::Constants::MOVE_FORM_ACTION', 'move')
        stub_const('BusinessRules::Constants::DEFAULT_FORM_ACTION', 'default')
      end

      it 'sets current_action to MOVE_FORM_ACTION' do
        test_field_states = { 'field1' => {} }
        evaluator.instance_variable_set(:@field_states, test_field_states)
        allow(evaluator).to receive(:skip_field?).and_return(false)

        action = [{ 'name' => ['field1'], 'property' => 'enable' }]

        expect(evaluator).to receive(:skip_field?).with('field1', anything, 'move')
        evaluator.send(:process_actions, action, false)
      end
    end

    context 'when action is not move_workspace' do
      let(:options_with_update) { { form_type: :edit_form, current_action: :update } }
      let(:evaluator) { described_class.new(current_state, field_states, user_states, options_with_update) }

      before do
        stub_const('Itil::ApiProblemConstants::MOVE_WS_ACTIONS', [:move_workspace, :move_ws])
        stub_const('BusinessRules::Constants::MOVE_FORM_ACTION', 'move')
        stub_const('BusinessRules::Constants::DEFAULT_FORM_ACTION', 'default')
      end

      it 'sets current_action to DEFAULT_FORM_ACTION' do
        test_field_states = { 'field1' => {} }
        evaluator.instance_variable_set(:@field_states, test_field_states)
        allow(evaluator).to receive(:skip_field?).and_return(false)

        action = [{ 'name' => ['field1'], 'property' => 'enable' }]

        expect(evaluator).to receive(:skip_field?).with('field1', anything, 'default')
        evaluator.send(:process_actions, action, false)
      end
    end
  end

  describe '#process_single_action' do
    let(:evaluator) { described_class.new(current_state, field_states, user_states, options) }

    it 'enables field' do
      evaluator.send(:process_single_action, 'description', :enable, {}, false)

      expect(field_states['description'][:editable]).to be true
    end

    it 'disables field' do
      evaluator.send(:process_single_action, 'description', :disable, {}, false)

      expect(field_states['description'][:editable]).to be false
    end

    it 'mandates field' do
      evaluator.send(:process_single_action, 'description', :mandate, {}, false)

      expect(field_states['description'][:mandatory]).to be true
    end

    it 'unmandates field' do
      field_states['description'] = { mandatory: true }
      evaluator.send(:process_single_action, 'description', :unmandate, {}, false)

      expect(field_states['description'][:mandatory]).to be false
    end

    it 'handles populate action' do
      evaluator.send(:process_single_action, 'description', :populate, { 'values' => [1] }, false)

      expect(field_states['description'][:populate]).to be true
    end

    it 'handles remove action' do
      evaluator.send(:process_single_action, 'description', :remove, { 'values' => [1] }, false)

      expect(field_states['description'][:remove]).to be true
    end

    it 'reverses enable action' do
      evaluator.send(:process_single_action, 'description', :enable, {}, true)

      expect(field_states['description'][:editable]).to be false
    end

    it 'reverses mandate action' do
      evaluator.send(:process_single_action, 'description', :mandate, {}, true)

      expect(field_states['description'][:mandatory]).to be false
    end

    it 'handles unsupported property gracefully' do
      evaluator.send(:process_single_action, 'description', :unsupported, {}, false)

      # Should not raise an error, just do nothing
      expect(field_states['description']).to eq({})
    end
  end

  describe '#get_field_hash' do
    let(:evaluator) { described_class.new(current_state, field_states, user_states, options) }

    it 'returns existing field hash' do
      field_states['description'] = { mandatory: true }
      result = evaluator.send(:get_field_hash, 'description')

      expect(result).to eq({ mandatory: true })
    end

    it 'creates new field hash if missing' do
      result = evaluator.send(:get_field_hash, 'new_field')

      expect(field_states['new_field']).to eq({})
      expect(result).to eq({})
    end
  end

  describe '#handle_populate_action' do
    let(:evaluator) { described_class.new(current_state, field_states, user_states, options) }

    it 'sets populate flag to true' do
      action = { 'values' => [1, 2, 3] }
      field_hash = {}

      evaluator.send(:handle_populate_action, field_hash, action, false)

      expect(field_hash[:populate]).to be true
      expect(field_hash[:populate_values]).to eq([1, 2, 3])
    end

    it 'removes remove flag when populating' do
      action = { 'values' => [1, 2, 3] }
      field_hash = { remove: true }

      evaluator.send(:handle_populate_action, field_hash, action, false)

      expect(field_hash[:remove]).to be false
      expect(field_hash[:remove_values]).to be_nil
    end

    it 'reverses populate action' do
      action = { 'values' => [1, 2, 3] }
      field_hash = {}

      evaluator.send(:handle_populate_action, field_hash, action, true)

      expect(field_hash[:populate]).to be false
    end

    it 'populates child field when nested_levels present' do
      action = {
        'values' => [{ display_id: 1, 'nested_options' => [{ display_id: 10 }] }],
        'nested_levels' => %w[category sub_category]
      }
      field_hash = {}

      evaluator.send(:handle_populate_action, field_hash, action, false)

      expect(field_states['category'][:populate]).to be true
    end

    it 'handles empty nested_options' do
      action = {
        'values' => [{ display_id: 1 }],
        'nested_levels' => %w[category sub_category]
      }
      field_hash = {}

      evaluator.send(:handle_populate_action, field_hash, action, false)

      expect(field_states['category'][:populate]).to be true
    end

    it 'handles nested_levels with next level' do
      action = {
        'values' => [{ display_id: 1 }],
        'nested_levels' => %w[category sub_category item]
      }
      field_hash = {}

      evaluator.send(:handle_populate_action, field_hash, action, false)

      expect(field_states['category'][:populate]).to be true
    end
  end

  describe '#handle_remove_action' do
    let(:evaluator) { described_class.new(current_state, field_states, user_states, options) }

    it 'sets remove flag to true' do
      action = { 'values' => [{ display_id: 1 }, 2] }
      field_hash = {}

      evaluator.send(:handle_remove_action, field_hash, action, false)

      expect(field_hash[:remove]).to be true
      expect(field_hash[:remove_values]).to eq([1, 2])
    end

    it 'reverses remove action' do
      action = { 'values' => [1, 2] }
      field_hash = {}

      evaluator.send(:handle_remove_action, field_hash, action, true)

      expect(field_hash[:remove]).to be false
    end

    it 'populates child field when nested_levels present' do
      action = {
        'property' => 'remove',
        'values' => [{ display_id: 1 }],
        'nested_levels' => %w[category]
      }
      field_hash = {}

      evaluator.send(:handle_remove_action, field_hash, action, false)

      expect(field_hash[:remove]).to be true
      expect(field_states['category'][:populate]).to be true
    end

    it 'handles remove without populating child when reversed' do
      action = {
        'values' => [{ display_id: 1 }],
        'nested_levels' => %w[category]
      }
      field_hash = {}

      evaluator.send(:handle_remove_action, field_hash, action, true)

      expect(field_hash[:remove]).to be false
      expect(field_states['category']).to be_nil
    end

    it 'handles remove with populate' do
      action = { 'values' => [1, 2] }
      field_hash = { populate: true }

      evaluator.send(:handle_remove_action, field_hash, action, false)

      expect(field_hash[:remove]).to be true
      expect(field_hash[:populate]).to be true
    end
  end

  describe '#populate_child_field_hash' do
    let(:evaluator) { described_class.new(current_state, field_states, user_states, options) }

    it 'populates child field with nested options' do
      action = {
        'values' => [{ display_id: 1, 'nested_options' => [{ display_id: 10 }] }],
        'nested_levels' => %w[category sub_category]
      }

      evaluator.send(:handle_populate_action, {}, action, false)

      expect(field_states['category'][:populate]).to be true
      expect(field_states['sub_category']).to be_present
    end

    it 'skips when nested_levels is blank' do
      action = {
        'values' => [{ display_id: 1 }],
        'nested_levels' => []
      }

      evaluator.send(:handle_populate_action, {}, action, false)

      expect(field_states['category']).to be_nil
    end
  end

  describe '#skip_field?' do
    let(:evaluator) { described_class.new(current_state, field_states, user_states, options) }

    before do
      stub_const('ItilBusinessRule::Constants::MOVE_FORM_ACTION', 'move')
      stub_const('ItilBusinessRule::Constants::DEFAULT_FORM_ACTION', 'default')
    end

    it 'returns true when field_valid_for_action returns false' do
      action = { 'execute_on' => { 'group_id' => ['default'] } }
      allow(evaluator).to receive(:field_valid_for_action?).and_return(false)

      result = evaluator.send(:skip_field?, 'group_id', action, 'move')

      expect(result).to be true
    end

    it 'returns false when field_valid_for_action returns true' do
      action = { 'execute_on' => { 'group_id' => ['move'] } }
      allow(evaluator).to receive(:field_valid_for_action?).and_return(true)

      result = evaluator.send(:skip_field?, 'group_id', action, 'move')

      expect(result).to be false
    end
  end

  describe '#field_valid_for_action?' do
    let(:evaluator) { described_class.new(current_state, field_states, user_states, options) }

    before do
      stub_const('ItilBusinessRule::Constants::MOVE_FORM_ACTION', 'move')
      stub_const('ItilBusinessRule::Constants::DEFAULT_FORM_ACTION', 'default')
    end

    context 'when field_name is move_entity_ws' do
      it 'returns true when current_action is move' do
        action = {}
        result = evaluator.send(:field_valid_for_action?, 'move_entity_ws', action, 'move')

        expect(result).to be true
      end

      it 'returns false when current_action is default' do
        action = {}
        result = evaluator.send(:field_valid_for_action?, 'move_entity_ws', action, 'default')

        expect(result).to be false
      end
    end

    context 'when execute_on is specified for the field' do
      it 'returns true when current_action is in allowed_actions' do
        action = { 'execute_on' => { 'group_id' => %w[move default] } }

        result = evaluator.send(:field_valid_for_action?, 'group_id', action, 'move')

        expect(result).to be true
      end

      it 'returns false when current_action is not in allowed_actions' do
        action = { 'execute_on' => { 'group_id' => ['default'] } }

        result = evaluator.send(:field_valid_for_action?, 'group_id', action, 'move')

        expect(result).to be false
      end
    end

    context 'when execute_on is not specified for the field' do
      it 'defaults to DEFAULT_FORM_ACTION and returns true for default action' do
        action = {}

        result = evaluator.send(:field_valid_for_action?, 'group_id', action, 'default')

        expect(result).to be true
      end

      it 'defaults to DEFAULT_FORM_ACTION and returns false for move action' do
        action = {}

        result = evaluator.send(:field_valid_for_action?, 'group_id', action, 'move')

        expect(result).to be false
      end
    end
  end
end

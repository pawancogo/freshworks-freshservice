# frozen_string_literal: true

RSpec.describe ItilBusinessRule::Services::ExecutorConfigs::RulesProcessor, type: :unit do
  let(:condition_evaluator_class) { class_double('ItilBusinessRule::Services::ExecutorConfigs::ConditionEvaluator') }
  let(:condition_evaluator_instance) { instance_double('ItilBusinessRule::Services::ExecutorConfigs::ConditionEvaluator') }
  let(:performed_actions_map) { instance_double('ItilBusinessRule::Services::PerformedActionsMap') }
  let(:user_interface) { instance_double('Users::Services::PublicInterface') }
  let(:user_details) { { 'current_user_id' => 123, 'department' => 'IT' } }

  let(:rules_list) do
    [
      {
        'id' => 1,
        'name' => 'Non-reversible rule',
        'is_validation' => false,
        'is_reversible' => false,
        'condition_data' => { 'all' => [{ 'name' => 'priority', 'value' => ['High'] }] },
        'action_data' => { 'action' => [{ 'property' => 'status', 'name' => ['Open', 'In Progress'] }] }
      },
      {
        'id' => 2,
        'name' => 'Reversible rule',
        'is_validation' => false,
        'is_reversible' => true,
        'condition_data' => { 'any' => [{ 'name' => 'category', 'value' => ['Bug'] }] },
        'action_data' => { 'action' => [{ 'property' => 'assignee', 'name' => %w[John Jane] }] }
      },
      {
        'id' => 3,
        'name' => 'Validation rule',
        'is_validation' => true,
        'is_reversible' => true,
        'condition_data' => { 'all' => [{ 'name' => 'impact', 'value' => ['Critical'] }] },
        'action_data' => { 'action' => [{ 'property' => 'urgency', 'name' => ['High'] }] }
      }
    ]
  end

  before do
    # Stub Users::Services::PublicInterface
    stub_const('Users::Services::PublicInterface', class_double('Users::Services::PublicInterface').as_stubbed_const)

    allow(Users::Services::PublicInterface).to receive(:new).and_return(user_interface)
    allow(user_interface).to receive(:user_details_for_business_rules).and_return(user_details)
    allow(ItilBusinessRule::Services::PerformedActionsMap).to receive(:new).and_return(performed_actions_map)
    allow(condition_evaluator_class).to receive(:new).and_return(condition_evaluator_instance)
    allow(condition_evaluator_instance).to receive(:handle_restricted_user_fields)
    allow(performed_actions_map).to receive(:key?).and_return(false)
    allow(performed_actions_map).to receive(:value).and_return([])
    allow(performed_actions_map).to receive(:add)
  end

  subject(:processor) do
    described_class.new(
      rules_list: rules_list,
      condition_evaluator: condition_evaluator_class
    )
  end

  describe 'constants' do
    describe 'KEYS' do
      it 'defines correct key mappings for ember_api context' do
        expect(described_class::KEYS[:ember_api][:validation_key]).to eq('is_validation')
        expect(described_class::KEYS[:ember_api][:reversal_key]).to eq('is_reversible')
        expect(described_class::KEYS[:ember_api][:actions_array_key_chain]).to eq(%w(action_data action))
      end

      it 'defines correct key mappings for executor context' do
        expect(described_class::KEYS[:executor][:validation_key]).to eq(:validation)
        expect(described_class::KEYS[:executor][:reversal_key]).to eq(:reverse)
        expect(described_class::KEYS[:executor][:actions_array_key_chain]).to eq([:action, 'action'])
      end
    end
  end

  describe 'initialization' do
    it 'sets instance variables correctly' do
      expect(processor.instance_variable_get(:@rules_list)).to eq(rules_list)
      expect(processor.instance_variable_get(:@condition_evaluator)).to eq(condition_evaluator_class)
    end

    it 'uses default condition evaluator when not provided' do
      default_processor = described_class.new(rules_list: rules_list)
      expect(default_processor.instance_variable_get(:@condition_evaluator))
        .to eq(ItilBusinessRule::Services::ExecutorConfigs::ConditionEvaluator)
    end
  end

  describe '#process_rules' do
    it 'gets user details for business rules' do
      processor.process_rules

      expect(Users::Services::PublicInterface).to have_received(:new)
      expect(user_interface).to have_received(:user_details_for_business_rules)
    end

    it 'creates performed actions map' do
      processor.process_rules

      expect(ItilBusinessRule::Services::PerformedActionsMap).to have_received(:new)
    end

    it 'calls handle_overriding_reversals with user details and map' do
      expect(processor).to receive(:handle_overriding_reversals).with(user_details, performed_actions_map)
      processor.process_rules
    end

    it 'processes condition evaluation for each rule' do
      processor.process_rules

      expect(condition_evaluator_class).to have_received(:new).exactly(3).times
      expect(condition_evaluator_instance).to have_received(:handle_restricted_user_fields).exactly(3).times
    end

    context 'with reversible non-validation rules' do
      it 'creates virtual rules for reversible actions' do
        allow(performed_actions_map).to receive(:key?).with('assignee').and_return(true)
        allow(performed_actions_map).to receive(:value).with('assignee').and_return(['Previous User'])

        result = processor.process_rules

        # Should have 4 rules: 1 non-reversible + 2 from reversible rule + 1 validation rule
        expect(result.length).to eq(4)

        # Find the reversible rule variants
        reversible_rules = result.select { |r| r['id'] == 2 }
        expect(reversible_rules.length).to eq(2)

        # One should have reversal, one should not
        with_reversal = reversible_rules.find { |r| r['is_reversible'] }
        without_reversal = reversible_rules.find { |r| !r['is_reversible'] }

        expect(with_reversal).to be_present
        expect(without_reversal).to be_present
        expect(without_reversal['is_reversible']).to be false
      end
    end

    context 'with validation rules' do
      it 'does not create virtual rules for validation rules even if reversible' do
        result = processor.process_rules

        validation_rules = result.select { |r| r['is_validation'] }
        expect(validation_rules.length).to eq(1)
        expect(validation_rules.first['id']).to eq(3)
      end
    end

    context 'with non-reversible rules' do
      it 'returns rules unchanged' do
        result = processor.process_rules

        non_reversible_rule = result.find { |r| r['id'] == 1 }
        expect(non_reversible_rule).to eq(rules_list.first)
      end
    end
  end

  describe 'private methods' do
    describe '#handle_overriding_reversals' do
      it 'evaluates conditions for each rule' do
        processor.send(:handle_overriding_reversals, user_details, performed_actions_map)

        # Should create condition evaluator for each rule
        expect(condition_evaluator_class).to have_received(:new)
          .with(user_details: user_details, condition_data: rules_list[0]['condition_data']['all'])
        expect(condition_evaluator_class).to have_received(:new)
          .with(user_details: user_details, condition_data: rules_list[1]['condition_data']['any'])
        expect(condition_evaluator_class).to have_received(:new)
          .with(user_details: user_details, condition_data: rules_list[2]['condition_data']['all'])
      end

      it 'handles rules with different condition data structures' do
        rules_with_symbol_keys = [
          {
            'id' => 4,
            'is_validation' => false,
            'is_reversible' => false,
            condition: { 'all' => [{ 'name' => 'test' }] }
          }
        ]

        processor_with_symbols = described_class.new(
          rules_list: rules_with_symbol_keys,
          condition_evaluator: condition_evaluator_class
        )

        processor_with_symbols.send(:handle_overriding_reversals, user_details, performed_actions_map)

        expect(condition_evaluator_class).to have_received(:new)
          .with(user_details: user_details, condition_data: rules_with_symbol_keys[0][:condition]['all'])
      end

      it 'handles rules with no condition data' do
        rules_without_conditions = [
          {
            'id' => 5,
            'is_validation' => false,
            'is_reversible' => false,
            'action_data' => { 'action' => [] }
          }
        ]

        processor_without_conditions = described_class.new(
          rules_list: rules_without_conditions,
          condition_evaluator: condition_evaluator_class
        )

        expect do
          processor_without_conditions.send(:handle_overriding_reversals, user_details, performed_actions_map)
        end.not_to raise_error

        expect(condition_evaluator_class).to have_received(:new)
          .with(user_details: user_details, condition_data: nil)
      end

      it 'flattens the result array' do
        result = processor.send(:handle_overriding_reversals, user_details, performed_actions_map)

        expect(result).to be_an(Array)
        # Result should be flattened (no nested arrays)
        expect(result.any? { |item| item.is_a?(Array) }).to be false
      end
    end

    describe '#add_to_performed_actions' do
      let(:rule_with_actions) do
        {
          'action_data' => {
            'action' => [
              { 'property' => 'status', 'name' => ['Open'] },
              { 'property' => 'assignee', 'name' => %w[John Jane] }
            ]
          }
        }
      end

      it 'adds each action to the performed actions map' do
        processor.send(:add_to_performed_actions, performed_actions_map, rule_with_actions)

        expect(performed_actions_map).to have_received(:add).with('status', ['Open'])
        expect(performed_actions_map).to have_received(:add).with('assignee', %w[John Jane])
      end

      it 'returns nil' do
        result = processor.send(:add_to_performed_actions, performed_actions_map, rule_with_actions)
        expect(result).to be_nil
      end

      context 'when rule has no actions' do
        let(:rule_without_actions) { { 'action_data' => {} } }

        it 'does not call add on the map' do
          processor.send(:add_to_performed_actions, performed_actions_map, rule_without_actions)

          expect(performed_actions_map).not_to have_received(:add)
        end
      end
    end

    describe '#performed_actions_map' do
      it 'creates a new PerformedActionsMap instance' do
        result = processor.send(:performed_actions_map)

        expect(ItilBusinessRule::Services::PerformedActionsMap).to have_received(:new)
        expect(result).to eq(performed_actions_map)
      end
    end
  end

  describe 'action modification with performed actions map' do
    let(:rules_with_existing_actions) do
      [
        {
          'id' => 1,
          'is_validation' => false,
          'is_reversible' => true,
          'condition_data' => { 'all' => [] },
          'action_data' => { 'action' => [{ 'property' => 'assignee', 'name' => %w[John Jane Bob] }] }
        }
      ]
    end

    before do
      allow(performed_actions_map).to receive(:key?).with('assignee').and_return(true)
      allow(performed_actions_map).to receive(:value).with('assignee').and_return(['Jane'])
    end

    subject(:processor_with_existing) do
      described_class.new(
        rules_list: rules_with_existing_actions,
        condition_evaluator: condition_evaluator_class
      )
    end

    it 'removes performed actions from the action names in virtual rule' do
      result = processor_with_existing.process_rules

      # Should have 2 rules: with reversal and without reversal
      expect(result.length).to eq(2)

      with_reversal = result.find { |r| r['is_reversible'] }
      modified_action = with_reversal['action_data']['action'].first

      # 'Jane' should be removed from the names
      expect(modified_action['name']).to eq(%w[John Bob])
    end

    it 'adds the virtual rule actions to the performed actions map' do
      processor_with_existing.process_rules

      expect(performed_actions_map).to have_received(:add).with('assignee', %w[John Bob])
    end
  end

  describe 'edge cases' do
    context 'with empty rules list' do
      let(:empty_rules) { [] }

      subject(:empty_processor) do
        described_class.new(
          rules_list: empty_rules,
          condition_evaluator: condition_evaluator_class
        )
      end

      it 'handles empty rules list gracefully' do
        result = empty_processor.process_rules

        expect(result).to eq([])
        expect(condition_evaluator_class).not_to have_received(:new)
      end
    end

    context 'when user details service fails' do
      before do
        allow(user_interface).to receive(:user_details_for_business_rules)
          .and_raise(StandardError, 'User service error')
      end

      it 'propagates the error' do
        expect { processor.process_rules }
          .to raise_error(StandardError, 'User service error')
      end
    end

    context 'when condition evaluator fails' do
      before do
        allow(condition_evaluator_instance).to receive(:handle_restricted_user_fields)
          .and_raise(StandardError, 'Condition evaluation failed')
      end

      it 'propagates the error' do
        expect { processor.process_rules }
          .to raise_error(StandardError, 'Condition evaluation failed')
      end
    end

    context 'when performed actions map fails' do
      before do
        allow(ItilBusinessRule::Services::PerformedActionsMap).to receive(:new)
          .and_raise(StandardError, 'Map creation failed')
      end

      it 'propagates the error' do
        expect { processor.process_rules }
          .to raise_error(StandardError, 'Map creation failed')
      end
    end
  end

  describe 'deep duplication behavior' do
    let(:rules_with_nested_data) do
      [
        {
          'id' => 1,
          'is_validation' => false,
          'is_reversible' => true,
          'condition_data' => { 'all' => [{ 'nested' => { 'deep' => 'value' } }] },
          'action_data' => { 'action' => [{ 'property' => 'field', 'name' => ['test'], 'meta' => { 'key' => 'value' } }] }
        }
      ]
    end

    subject(:nested_processor) do
      described_class.new(
        rules_list: rules_with_nested_data,
        condition_evaluator: condition_evaluator_class
      )
    end

    it 'creates independent deep copies of rules' do
      result = nested_processor.process_rules

      expect(result.length).to eq(2)

      with_reversal = result.find { |r| r['is_reversible'] }
      without_reversal = result.find { |r| !r['is_reversible'] }

      # Modify the original rule
      rules_with_nested_data[0]['condition_data']['all'][0]['nested']['deep'] = 'modified'

      # Virtual rules should not be affected
      expect(with_reversal['condition_data']['all'][0]['nested']['deep']).to eq('value')
      expect(without_reversal['condition_data']['all'][0]['nested']['deep']).to eq('value')
    end
  end

  describe 'execute_on slicing behavior' do
    let(:rules_with_execute_on) do
      [
        {
          'id' => 1,
          'is_validation' => false,
          'is_reversible' => true,
          'condition_data' => { 'all' => [] },
          'action_data' => {
            'action' => [
              {
                'property' => 'mandate',
                'name' => %w[group_id owner_id status],
                'execute_on' => { 'group_id' => ['move'], 'owner_id' => ['default'], 'status' => %w[move default] }
              }
            ]
          }
        }
      ]
    end

    subject(:execute_on_processor) do
      described_class.new(
        rules_list: rules_with_execute_on,
        condition_evaluator: condition_evaluator_class
      )
    end

    context 'when execute_on is present and performed_actions_map has matching property' do
      before do
        allow(performed_actions_map).to receive(:key?).with('mandate').and_return(true)
        allow(performed_actions_map).to receive(:value).with('mandate').and_return(['group_id'])
      end

      it 'slices execute_on to only include remaining action names after name subtraction' do
        result = execute_on_processor.process_rules

        with_reversal = result.find { |r| r['is_reversible'] }
        action = with_reversal['action_data']['action'].first

        expect(action['name']).to eq(%w[owner_id status])
        expect(action['execute_on'].keys).to contain_exactly('owner_id', 'status')
        expect(action['execute_on']).not_to have_key('group_id')
      end

      it 'preserves execute_on values for remaining fields' do
        result = execute_on_processor.process_rules

        with_reversal = result.find { |r| r['is_reversible'] }
        action = with_reversal['action_data']['action'].first

        expect(action['execute_on']['owner_id']).to eq(['default'])
        expect(action['execute_on']['status']).to eq(%w[move default])
      end

      it 'mutates execute_on hash via slice! when execute_on is present' do
        original_execute_on_keys = rules_with_execute_on[0]['action_data']['action'][0]['execute_on'].keys.dup

        result = execute_on_processor.process_rules

        with_reversal = result.find { |r| r['is_reversible'] }
        modified_execute_on = with_reversal['action_data']['action'].first['execute_on']

        expect(original_execute_on_keys).to eq(%w[group_id owner_id status])
        expect(modified_execute_on.keys.length).to eq(2)
        expect(modified_execute_on.key?('group_id')).to be false
      end

      it 'executes slice! on execute_on hash to remove subtracted names' do
        result = execute_on_processor.process_rules

        with_reversal = result.find { |r| r['is_reversible'] }
        action = with_reversal['action_data']['action'].first

        expect(action['execute_on']).to eq({
          'owner_id' => ['default'],
          'status' => %w[move default]
        })
        expect(action['name']).to eq(%w[owner_id status])
      end
    end

    context 'when execute_on is present but performed_actions_map has no matching property' do
      before do
        allow(performed_actions_map).to receive(:key?).with('mandate').and_return(false)
      end

      it 'does not modify execute_on when no names are subtracted' do
        result = execute_on_processor.process_rules

        with_reversal = result.find { |r| r['is_reversible'] }
        action = with_reversal['action_data']['action'].first

        expect(action['execute_on'].keys).to contain_exactly('group_id', 'owner_id', 'status')
      end
    end

    context 'when execute_on is nil' do
      let(:rules_without_execute_on) do
        [
          {
            'id' => 1,
            'is_validation' => false,
            'is_reversible' => true,
            'condition_data' => { 'all' => [] },
            'action_data' => {
              'action' => [
                {
                  'property' => 'mandate',
                  'name' => %w[group_id owner_id status]
                }
              ]
            }
          }
        ]
      end

      subject(:no_execute_on_processor) do
        described_class.new(
          rules_list: rules_without_execute_on,
          condition_evaluator: condition_evaluator_class
        )
      end

      before do
        allow(performed_actions_map).to receive(:key?).with('mandate').and_return(true)
        allow(performed_actions_map).to receive(:value).with('mandate').and_return(['group_id'])
      end

      it 'does not raise error when execute_on is not present' do
        expect { no_execute_on_processor.process_rules }.not_to raise_error
      end
    end

    context 'with executor executor_context_processor' do
      let(:rules_with_execute_on_executor) do
        [
          {
            id: 1,
            validation: false,
            reverse: true,
            condition: { 'all' => [] },
            action: {
              'action' => [
                {
                  'property' => 'mandate',
                  'name' => %w[group_id owner_id status],
                  'execute_on' => { 'group_id' => ['move'], 'owner_id' => ['default'], 'status' => %w[move default] }
                }
              ]
            }
          }
        ]
      end

      subject(:executor_context_processor) do
        described_class.new(
          rules_list: rules_with_execute_on_executor,
          condition_evaluator: condition_evaluator_class,
          ctx: :executor
        )
      end

      before do
        allow(performed_actions_map).to receive(:key?).with('mandate').and_return(true)
        allow(performed_actions_map).to receive(:value).with('mandate').and_return(['group_id'])
      end

      it 'slices execute_on in executor context after name subtraction' do
        result = executor_context_processor.process_rules

        with_reversal = result.find { |r| r[:reverse] }
        action = with_reversal[:action]['action'].first

        expect(action['name']).to eq(%w[owner_id status])
        expect(action['execute_on'].keys).to contain_exactly('owner_id', 'status')
      end
    end
  end
end

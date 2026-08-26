# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ItilBusinessRule::Executor::Base, type: :service do
  class ConcreteExecutor < ItilBusinessRule::Executor::Base
    def initialize(*args)
      @rule_processor_class = nil
      @action_evaluator_class = nil
      super
    end

    def create_rule_processor
      @rule_processor_class ||= Class.new do
        def run_rules(_rules)
        end
      end.new
    end

    def create_action_evaluator
      @action_evaluator_class ||= Class.new do
        def execute
          { errors: [] }
        end
      end.new
    end
  end

  describe '#initialize' do
    let(:current_entity) { { status: 2 } }
    let(:saved_entity) { { id: 1, status: 1 } }
    let(:meta_info) { { problem: { status: { mandatory: false } } } }
    let(:rule_filter) { { form_type: :edit_form, user_type: :agent, module_type: :problem, rule_type: :server_side, workspace_id: 1 } }
    let(:options) { { is_mobile: false } }

    it 'initializes with correct attributes' do
      executor = ConcreteExecutor.new(current_entity, saved_entity, meta_info, rule_filter, options)

      expect(executor.instance_variable_get(:@current_entity)).to eq(current_entity)
      expect(executor.instance_variable_get(:@saved_entity)).to eq(saved_entity)
      expect(executor.instance_variable_get(:@rule_filter)).to eq(rule_filter)
      expect(executor.field_hash).to eq(meta_info)
      expect(executor.instance_variable_get(:@options)).to eq(options)
    end

    it 'stores current_entity in RequestStore' do
      ConcreteExecutor.new(current_entity, saved_entity, meta_info, rule_filter, options)

      expect(RequestStore.store[:current_entity]).to eq(saved_entity)
    end
  end

  describe '#execute' do
    let(:current_entity) { { status: 2 } }
    let(:saved_entity) { { id: 1, status: 1 } }
    let(:meta_info) { { problem: { status: { mandatory: false } } } }
    let(:rule_filter) { { form_type: :edit_form, user_type: :agent, module_type: :problem, rule_type: :server_side, workspace_id: 1 } }
    let(:options) { {} }
    let(:rule_processor) { double('RulesProcessor') }
    let(:action_evaluator) { double('ActionEvaluator') }

    it 'returns early when no rules exist' do
      executor = ConcreteExecutor.new(current_entity, saved_entity, meta_info, rule_filter, options)

      allow(executor).to receive(:fetch_rules).and_return([])

      expect(executor).not_to receive(:process_rules)
      executor.execute
    end

    it 'processes rules when they exist' do
      rules = [{ id: 1, action: { 'action' => [] } }]
      executor = ConcreteExecutor.new(current_entity, saved_entity, meta_info, rule_filter, options)

      allow(executor).to receive(:fetch_rules).and_return(rules)

      # Mock the rule processor and action evaluator created by the executor
      processor = double('RulesProcessor')
      action_eval = double('ActionEvaluator')
      allow(executor).to receive(:create_rule_processor).and_return(processor)
      allow(executor).to receive(:create_action_evaluator).and_return(action_eval)
      allow(processor).to receive(:run_rules)
      allow(action_eval).to receive(:execute).and_return({ errors: [] })

      executor.execute

      expect(processor).to have_received(:run_rules).with(rules)
    end

    it 'validates after processing rules' do
      rules = [{ id: 1, action: { 'action' => [] } }]
      executor = ConcreteExecutor.new(current_entity, saved_entity, meta_info, rule_filter, options)

      allow(executor).to receive(:fetch_rules).and_return(rules)

      # Mock the rule processor and action evaluator created by the executor
      processor = double('RulesProcessor')
      action_eval = double('ActionEvaluator')
      allow(executor).to receive(:create_rule_processor).and_return(processor)
      allow(executor).to receive(:create_action_evaluator).and_return(action_eval)
      allow(processor).to receive(:run_rules)
      allow(action_eval).to receive(:execute).and_return({ errors: [] })

      executor.execute

      expect(action_eval).to have_received(:execute)
    end
  end

  describe '#create_rule_processor' do
    it 'can be called on ConcreteExecutor' do
      executor = ConcreteExecutor.new({}, {}, {}, {}, {})
      processor = executor.send(:create_rule_processor)
      expect(processor).to respond_to(:run_rules)
    end
  end

  describe '#create_action_evaluator' do
    it 'can be called on ConcreteExecutor' do
      executor = ConcreteExecutor.new({}, {}, {}, {}, {})
      evaluator = executor.send(:create_action_evaluator)
      expect(evaluator).to respond_to(:execute)
    end
  end

  describe '#fetch_rules' do
    let(:business_rule) do
      double('BusinessRule',
             id: 1,
             workspace_id: 1,
             module_type: 1,
             user_type: 1,
             form_type: 2,
             condition_data: { 'all' => [] },
             action_data: { 'action' => [] },
             reversible?: false,
             validation?: true)
    end
    let(:rules_processor) { double('RulesProcessor', process_rules: []) }
    let(:business_rules_finder) { instance_double('ItilBusinessRule::Services::BusinessRulesFinder') }

    before do
      allow(::ItilBusinessRule::Services::BusinessRulesFinder).to receive(:new).and_return(business_rules_finder)
      allow(Workspace).to receive(:ws_execution_rules_order).and_return([business_rule])
      allow(ItilBusinessRule::Services::ExecutorConfigs::RulesProcessor).to receive(:new).and_return(rules_processor)
    end

    it 'includes workspace_id in query when provided' do
      rule_filter = { form_type: :edit_form, user_type: :agent, module_type: :problem, rule_type: :server_side, workspace_id: 1 }
      executor = ConcreteExecutor.new({}, {}, {}, rule_filter, {})

      allow(business_rules_finder).to receive(:fetch_rules).with(rule_filter).and_return([business_rule])

      result = executor.send(:fetch_rules)

      expect(business_rules_finder).to have_received(:fetch_rules).with(rule_filter)
      expect(result).to be_an(Array)
    end

    it 'does not include workspace_id in query when not provided' do
      rule_filter = { form_type: :edit_form, user_type: :agent, module_type: :problem, rule_type: :server_side }
      executor = ConcreteExecutor.new({}, {}, {}, rule_filter, {})

      allow(business_rules_finder).to receive(:fetch_rules).with(rule_filter).and_return([business_rule])

      result = executor.send(:fetch_rules)

      expect(business_rules_finder).to have_received(:fetch_rules).with(rule_filter)
      expect(result).to be_an(Array)
    end
  end

  describe '#merged_field_state' do
    let(:current_entity) { { status: 2 } }
    let(:saved_entity) { { id: 1, status: 1 } }
    let(:meta_info) { { problem: { description_html: { mandatory: true } } } }
    let(:rule_filter) { { form_type: :edit_form, user_type: :agent, module_type: :problem, rule_type: :server_side } }
    let(:options) { {} }

    it 'merges field states with meta_info' do
      field_hash = { problem: { description_html: { mandatory: true } } }
      executor = ConcreteExecutor.new(current_entity, saved_entity, field_hash, rule_filter, options)

      # Set required field state that should be merged with meta_info
      executor.instance_variable_set(:@required_field_states, { 'description_html' => { mandatory: false } })

      result = executor.send(:merged_field_state)

      # The method merges @required_field_states with @field_hash[:problem]
      expect(result['description_html']).to be_present
    end

    it 'preserves unmerged fields' do
      executor = ConcreteExecutor.new(current_entity, saved_entity, meta_info, rule_filter, options)
      executor.instance_variable_set(:@required_field_states, { 'field1' => { mandatory: false } })

      result = executor.send(:merged_field_state)

      expect(result['field1'][:mandatory]).to be false
    end
  end

  describe '#construct_rules_list' do
    let(:current_entity) { { status: 2 } }
    let(:saved_entity) { { id: 1, status: 1 } }
    let(:meta_info) { { problem: { status: { mandatory: false } } } }
    let(:rule_filter) { { form_type: :edit_form, user_type: :agent, module_type: :problem, rule_type: :server_side } }
    let(:options) { {} }

    it 'constructs rules list correctly' do
      business_rule = double('BusinessRule',
                             id: 123,
                             user_type: 1,
                             form_type: 2,
                             condition_data: { 'all' => [] },
                             action_data: { 'action' => [] },
                             reversible?: false,
                             validation?: true)
      result = [business_rule]

      allow(Workspace).to receive(:ws_execution_rules_order).with(result, workspace_id: :asc, position: :asc).and_return(result)

      executor = ConcreteExecutor.new(current_entity, saved_entity, meta_info, rule_filter, options)

      rules_list = executor.send(:construct_rules_list, result)

      expect(rules_list.first[:id]).to eq(123)
      expect(rules_list.first[:reverse]).to be false
      expect(rules_list.first[:validation]).to be true
    end
  end

  describe '#create_rule_processor' do
    let(:current_entity) { { status: 2 } }
    let(:saved_entity) { { id: 1, status: 1 } }
    let(:meta_info) { { user: {}, problem: {} } }
    let(:rule_filter) { { module_type: :problem } }
    let(:options) { {} }

    it 'creates a ConditionEvaluator::Base instance' do
      executor = ItilBusinessRule::Executor::Base.new(current_entity, saved_entity, meta_info, rule_filter, options)
      allow(ItilBusinessRule::Executor::ConditionEvaluator::Base).to receive(:new).and_return(double('ConditionEvaluator'))

      executor.send(:create_rule_processor)

      expect(ItilBusinessRule::Executor::ConditionEvaluator::Base).to have_received(:new).with(
        current_entity,
        {},
        meta_info[:user],
        options
      )
    end
  end

  describe '#create_action_evaluator' do
    let(:current_entity) { { status: 2 } }
    let(:saved_entity) { { id: 1, status: 1 } }
    let(:meta_info) { { problem: {} } }
    let(:rule_filter) { { module_type: :problem } }
    let(:options) { {} }

    it 'creates an ActionEvaluator::Base instance' do
      executor = ItilBusinessRule::Executor::Base.new(current_entity, saved_entity, meta_info, rule_filter, options)
      allow(ItilBusinessRule::Executor::ActionEvaluator::Base).to receive(:new).and_return(double('ActionEvaluator'))
      allow(executor).to receive(:merged_field_state).and_return({})

      executor.send(:create_action_evaluator)

      expect(ItilBusinessRule::Executor::ActionEvaluator::Base).to have_received(:new).with(
        saved_entity,
        current_entity,
        {},
        options
      )
    end
  end

  describe '#setup_move_workspace_filter' do
    let(:current_entity) { { status: 2, workspace_id: 32 } }
    let(:saved_entity) { { id: 1, status: 1, workspace_id: 1 } }
    let(:meta_info) { { problem: {} } }
    let(:rule_filter) { { module_type: :problem } }

    context 'when action is move_workspace' do
      let(:options) { { current_action: :move_workspace } }

      before do
        stub_const('Itil::ApiProblemConstants::MOVE_WS_ACTIONS', [:move_workspace, :move_ws])
      end

      it 'sets default_entity in RequestStore' do
        ConcreteExecutor.new(current_entity, saved_entity, meta_info, rule_filter, options)

        expect(RequestStore.store[:default_entity]).to eq(saved_entity)
      end
    end

    context 'when action is not move_workspace' do
      let(:options) { { current_action: :update } }

      before do
        stub_const('Itil::ApiProblemConstants::MOVE_WS_ACTIONS', [:move_workspace, :move_ws])
      end

      it 'does not set default_entity in RequestStore' do
        RequestStore.store[:default_entity] = nil
        ConcreteExecutor.new(current_entity, saved_entity, meta_info, rule_filter, options)

        expect(RequestStore.store[:default_entity]).to be_nil
      end
    end
  end

  describe '#pre_process' do
    let(:current_entity) { { status: 2, workspace_id: 32 } }
    let(:saved_entity) { { id: 1, status: 1, workspace_id: 1 } }
    let(:meta_info) { { problem: {} } }
    let(:rule_filter) { { module_type: :problem } }

    before do
      stub_const('Itil::ApiProblemConstants::MOVE_WS_ACTIONS', [:move_workspace, :move_ws])
    end

    context 'when all conditions are met (edit_form, move_workspace action)' do
      let(:options) { { current_action: :move_workspace, form_type: :edit_form } }

      it 'sets entity_to_move in RequestStore' do
        RequestStore.store[:entity_to_move] = nil
        executor = ConcreteExecutor.new(current_entity, saved_entity, meta_info, rule_filter, options)

        executor.send(:pre_process)

        expect(RequestStore.store[:entity_to_move]).to eq(current_entity)
      end
    end

    context 'when form_type is not edit_form' do
      let(:options) { { current_action: :move_workspace, form_type: :new_form } }

      it 'does not set entity_to_move in RequestStore' do
        RequestStore.store[:entity_to_move] = nil
        executor = ConcreteExecutor.new(current_entity, saved_entity, meta_info, rule_filter, options)

        executor.send(:pre_process)

        expect(RequestStore.store[:entity_to_move]).to be_nil
      end
    end

    context 'when current_action is not in MOVE_WS_ACTIONS' do
      let(:options) { { current_action: :update, form_type: :edit_form } }

      it 'does not set entity_to_move in RequestStore' do
        RequestStore.store[:entity_to_move] = nil
        executor = ConcreteExecutor.new(current_entity, saved_entity, meta_info, rule_filter, options)

        executor.send(:pre_process)

        expect(RequestStore.store[:entity_to_move]).to be_nil
      end
    end
  end
end

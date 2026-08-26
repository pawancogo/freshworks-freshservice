# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Workflow::LoopOrchestrator, type: :worker do
  include TicketHelper
  include Itil::ItilModuleHelper
  include WorkflowsHelper
  include UsersHelper
  include Itil::ChangeHelper
  include Workflow::FunctionalDataUtil
  include WorkflowV2ExecutionHelper

  let(:module_id) { Workflow::WF_MODULES_LIST['ticket'] }

  before_all do
    @account = @account.make_current
    ActsAsTenant.current_tenant = @account
    @agent = add_agent(
      @account,
      name: Faker::Name.name,
      email: Faker::Internet.email,
      active: 1, role: 1, agent: 1,
      role_ids: [@account.roles.find_by(name: SpecConstants::ACCOUNT_ADMIN).id.to_s],
      ticket_permission: 1
    )
    @performer = @account.system_user_from_cache.make_current
  end

  before(:each) do
    allow(Account).to receive(:current).and_return(@account)
    allow(@account).to receive(:workflow_feature_enabled?).and_return(true)
    Account.current.enable_er_wf_execution_job_id!
    Account.current.enable_er_subflows!
    Account.current.enable_er_wf_loop_node!
    Account.current.enable_wf_seamless_exe!
    Account.current.enable_er_wf_approval_group_ui_migration!
    Account.current.enable_parallel_approvals!
    Account.current.enable_er_nonblocking_approvals!

    allow(BaseRedis).to receive(:get_key).and_call_original
    allow(BaseRedis).to receive(:set_key).and_call_original
    allow(BaseRedis).to receive(:remove_key).and_call_original
    allow(::Utils::TaggedLogger).to receive(:info)
    allow(Rails.logger).to receive(:info)
  end

  after(:all) do
    Account.current.clear_er_wf_execution_job_id!
    Account.current.clear_er_subflows!
    Account.current.clear_er_wf_loop_node!
    Account.current.clear_wf_seamless_exe!
    Account.current.clear_er_wf_approval_group_ui_migration!
    Account.current.clear_parallel_approvals!
    Account.current.clear_er_nonblocking_approvals!

    Current.wf_jid = nil
    Current.wf_event_trigger_ids = nil
    Account.current.workflows.destroy_all
  end

  let(:iteration_count)       { 3 }
  let(:test_execution_job_id) { SecureRandom.uuid }
  let(:test_wf_jid)           { SecureRandom.uuid }

  let(:main_workflow) { create_test_workflow(iteration_count: iteration_count) }
  let(:loop_workflow) { create_for_each_loop_block }
  let(:ticket)        { create_ticket }

  let(:loop_node) do
    configure_subflow_node(main_workflow.events.first, loop_workflow, Workflow::WORKFLOW_CONSTANTS[:loop_block].begin)
    main_workflow.nodes.last
  end

  let(:trigger_parent_event_data) do
    {
      event_id: loop_node.event.id,
      current_node: loop_node.wf_node,
      flow_root_class: loop_node.event.class.name
    }
  end

  before do
    allow(Current).to receive(:wf_jid).and_return(test_wf_jid)
    ticket.instance_variable_set(:@loop_node_id, loop_node.id)
    ticket.instance_variable_set(:@current_iteration, 0)
    ticket.instance_variable_set(:@total_iteration, iteration_count)
    BaseRedis.set_key(
      loop_trigger_event_data_key(test_execution_job_id, ticket),
      trigger_parent_event_data.to_json
    )
  end

  describe '#initialize' do
    it 'assigns all constructor arguments to accessible attributes' do
      base_ctx = Workflow::ContextManagers::WorkflowContextManager.new(
        flow_root: loop_node.event,
        workflow: main_workflow,
        evaluate_on: ticket
      )

      orchestrator = Workflow::LoopOrchestrator.new(
        flow_root: loop_node.event,
        workflow: main_workflow,
        evaluate_on: ticket,
        doer: @performer,
        execution_job_id: test_execution_job_id,
        current_node: loop_node.wf_node,
        base_context_manager: base_ctx
      )

      expect(orchestrator.flow_root).to           eq(loop_node.event)
      expect(orchestrator.current_node).to         eq(loop_node.wf_node)
      expect(orchestrator.execution_job_id).to     eq(test_execution_job_id)
      expect(orchestrator.workflow).to             eq(main_workflow)
      expect(orchestrator.evaluate_on).to          eq(ticket)
      expect(orchestrator.base_context_manager).to eq(base_ctx)
    end
  end

  describe '#infer_strategy_type' do
    let(:orchestrator) do
      Workflow::LoopOrchestrator.new(
        flow_root: loop_node.event,
        workflow: main_workflow,
        evaluate_on: ticket,
        execution_job_id: test_execution_job_id,
        current_node: loop_node.wf_node
      )
    end

    it 'returns :for_each for a for_loop subflow_def' do
      subflow_def = loop_workflow.subflow_defs.first
      expect(orchestrator.send(:infer_strategy_type, subflow_def)).to eq(:for_each)
    end

    it 'returns :do_while for a do_while_loop subflow_def' do
      subflow_def = create_do_while_loop_block.subflow_defs.first
      expect(orchestrator.send(:infer_strategy_type, subflow_def)).to eq(:do_while)
    end

    it 'raises InvalidStrategyError for an unrecognised wf_node type' do
      subflow_def = loop_workflow.subflow_defs.first
      subflow_def.wf_node = 99_999
      subflow_def.save!(validate: false)

      expect { orchestrator.send(:infer_strategy_type, subflow_def) }
        .to raise_error(Workflow::Exceptions::Loop::InvalidStrategyError, /Invalid strategy type: 99999/)
    ensure
      subflow_def.wf_node = Workflow::SubflowDef::TYPES[:for_loop]
      subflow_def.save!(validate: false)
    end
  end

  describe '#retrieve_collection_object' do
    let(:orchestrator) do
      Workflow::LoopOrchestrator.new(
        flow_root: loop_node.event,
        workflow: main_workflow,
        evaluate_on: ticket,
        execution_job_id: test_execution_job_id,
        current_node: loop_node.wf_node
      )
    end

    it 'returns the entry from @workflow_meta keyed by node_obj.wf_node' do
      data = { '0' => { 'value' => 1 }, '1' => { 'value' => 2 }, 'node_label_id' => 'L1' }
      ticket.instance_variable_set(:@workflow_meta, { loop_node.wf_node.to_s => data })

      expect(orchestrator.send(:retrieve_collection_object, loop_node)).to eq(data)
    end

    it 'falls back to @loop_block_meta when @workflow_meta does not contain the key' do
      data = { '0' => { 'value' => 10 }, 'node_label_id' => 'L2' }
      ticket.instance_variable_set(:@workflow_meta,    {})
      ticket.instance_variable_set(:@loop_block_meta, { loop_node.wf_node.to_s => data })

      expect(orchestrator.send(:retrieve_collection_object, loop_node)).to eq(data)
    end

    it 'returns [] when neither @workflow_meta nor @loop_block_meta has the key' do
      ticket.instance_variable_set(:@workflow_meta,    {})
      ticket.instance_variable_set(:@loop_block_meta, {})

      expect(orchestrator.send(:retrieve_collection_object, loop_node)).to eq([])
    end
  end

  describe '#retrieve_collection' do
    let(:orchestrator) do
      Workflow::LoopOrchestrator.new(
        flow_root: loop_node.event,
        workflow: main_workflow,
        evaluate_on: ticket,
        execution_job_id: test_execution_job_id,
        current_node: loop_node.wf_node
      )
    end

    it 'strips node_label_id from a pre-cached collection before returning it' do
      subflow_def = loop_workflow.subflow_defs.first
      context_mgr = Workflow::ContextManagers::LoopContextManager.new(
        flow_root: subflow_def, workflow: loop_workflow,
        evaluate_on: ticket, execution_job_id: test_execution_job_id
      )
      ticket.instance_variable_set(:@workflow_meta, {
        loop_node.wf_node.to_s => { '0' => { 'value' => 1 }, '1' => { 'value' => 2 }, 'node_label_id' => 'L1' }
      })

      result = orchestrator.send(:retrieve_collection, subflow_def, loop_node, context_mgr)

      expect(result.keys).to contain_exactly('0', '1')
      expect(result).not_to have_key('node_label_id')
    end
  end

  describe '#convert_and_store_object' do
    let(:orchestrator) do
      Workflow::LoopOrchestrator.new(
        flow_root: loop_node.event,
        workflow: main_workflow,
        evaluate_on: ticket,
        execution_job_id: test_execution_job_id,
        current_node: loop_node.wf_node
      )
    end

    let(:context_manager) do
      Workflow::ContextManagers::LoopContextManager.new(
        flow_root: loop_workflow.subflow_defs.first,
        workflow: loop_workflow,
        evaluate_on: ticket,
        execution_job_id: test_execution_job_id
      )
    end

    before do
      allow(orchestrator).to receive(:store_node_context)
      allow(orchestrator).to receive(:store_context_data)
    end

    it 'builds a ParserContext per item with data serialized to JSON for an Array-of-Hashes parser collection' do
      collection  = [{ 'user' => 'Alice', 'score' => 95 }, { 'user' => 'Bob', 'score' => 80 }]
      subflow_def = loop_workflow.subflow_defs.first

      normalized_result = orchestrator.send(:normalize_collection, collection, 'parser')

      expect(normalized_result.dig('0', 'value')).to eq(collection[0])
      expect(normalized_result.dig('1', 'value')).to eq(collection[1])

      result = orchestrator.send(:convert_and_store_object, subflow_def, collection, loop_node, context_manager)

      expect(result.keys).to contain_exactly('0', '1')

      expect(result['0']).to be_a(Workflow::Service::ParserContext)
      expect(result['1']).to be_a(Workflow::Service::ParserContext)

      expect(result['0'].data).to eq({ 'user' => 'Alice', 'score' => 95 }.to_json)
      expect(result['1'].data).to eq({ 'user' => 'Bob', 'score' => 80 }.to_json)
    end

    it 'ParserContext should handle all types of input' do
      input_data = { 'attr' => 1 }
      res = Workflow::Service::ParserContext.new(input_data, 'test')
      expect(res.data).to be_eql(input_data.to_json)

      input_data = { 'value' => 1 }
      res = Workflow::Service::ParserContext.new(input_data, 'test')
      expect(res.data).to be_eql(1)
    end
  end

  describe '#normalize_collection' do
    let(:orchestrator) do
      Workflow::LoopOrchestrator.new(
        flow_root: loop_node.event,
        workflow: main_workflow,
        evaluate_on: ticket,
        execution_job_id: test_execution_job_id,
        current_node: loop_node.wf_node
      )
    end

    it 'wraps each hash in { value: item } when parent_type is parser (Array of Hashes)' do
      result = orchestrator.send(:normalize_collection, [{ 'name' => 'Alice' }, { 'name' => 'Bob' }], 'parser')

      expect(result).to eq(
        '0' => { 'value' => { 'name' => 'Alice' } },
        '1' => { 'value' => { 'name' => 'Bob' } }
      )
    end

    it 'passes each hash through as-is when parent_type is not parser (Array of Hashes)' do
      result = orchestrator.send(:normalize_collection, [{ 'id' => 1 }, { 'id' => 2 }], 'reader')

      expect(result).to eq('0' => { 'id' => 1 }, '1' => { 'id' => 2 })
    end

    it 'wraps each scalar in { value: item } for an Array of scalars' do
      result = orchestrator.send(:normalize_collection, [10, 20, 30], 'parser')

      expect(result).to eq('0' => { 'value' => 10 }, '1' => { 'value' => 20 }, '2' => { 'value' => 30 })
    end

    it 'converts each key-value pair into an indexed entry for a Hash collection' do
      result = orchestrator.send(:normalize_collection, { 'alpha' => 100, 'beta' => 200 }, 'parser')

      expect(result).to eq('0' => { 'alpha' => 100 }, '1' => { 'beta' => 200 })
    end

    it 'raises InvalidCollectionError for an unsupported collection type' do
      expect { orchestrator.send(:normalize_collection, 'invalid_string', 'parser') }
        .to raise_error(Workflow::Exceptions::Loop::InvalidCollectionError, /Unsupported collection type: String/)
    end
  end

  describe '#collect_parent_trigger_event' do
    let(:orchestrator) do
      Workflow::LoopOrchestrator.new(
        flow_root: loop_node.event,
        workflow: main_workflow,
        evaluate_on: ticket,
        execution_job_id: test_execution_job_id,
        current_node: loop_node.wf_node
      )
    end

    it 'writes event_id, current_node, and flow_root_class to the LOOP_PARENT_TRIGGER_EVENT Redis key' do
      orchestrator.send(:collect_parent_trigger_event)

      expected_key = Itil::RedisKeys::LOOP_PARENT_TRIGGER_EVENT % {
        execution_job_id: test_execution_job_id,
        evaluate_on_id:   ticket.id,
        loop_node_id:     ticket.instance_variable_get(:@loop_node_id)
      }
      stored = JSON.parse(BaseRedis.get_key(expected_key))

      expect(stored['event_id']).to        eq(loop_node.event.id)
      expect(stored['current_node']).to    eq(loop_node.wf_node)
      expect(stored['flow_root_class']).to eq(loop_node.event.class.name)
    end
  end

  describe '#validate_collection!' do
    let(:orchestrator) do
      Workflow::LoopOrchestrator.new(
        flow_root: loop_node.event,
        workflow: main_workflow,
        evaluate_on: ticket,
        execution_job_id: test_execution_job_id,
        current_node: loop_node.wf_node
      )
    end

    it 'raises InvalidCollectionError for nil' do
      expect { orchestrator.send(:validate_collection!, nil) }
        .to raise_error(Workflow::Exceptions::Loop::InvalidCollectionError)
    end

    it 'raises InvalidCollectionError for an empty array' do
      expect { orchestrator.send(:validate_collection!, []) }
        .to raise_error(Workflow::Exceptions::Loop::InvalidCollectionError)
    end
  end

  describe '#execute' do
    context 'with current_node set (ForEach path)' do
      let(:orchestrator) do
        Workflow::LoopOrchestrator.new(
          flow_root: loop_node.event,
          workflow: main_workflow,
          evaluate_on: ticket,
          doer: @performer,
          execution_job_id: test_execution_job_id,
          current_node: loop_node.wf_node,
          base_context_manager: Workflow::ContextManagers::WorkflowContextManager.new(
            flow_root: loop_node.event,
            workflow: main_workflow,
            evaluate_on: ticket
          )
        )
      end

      before do
        ticket.instance_variable_set(:@workflow_meta, {
          loop_node.wf_node.to_s => {
            '0' => { 'value' => 1 }, '1' => { 'value' => 2 }, '2' => { 'value' => 3 },
            'node_label_id' => 'L1'
          }
        })
        allow(BaseRedis).to receive(:get_key).and_return(trigger_parent_event_data.to_json)
        allow_any_instance_of(Workflow::ContextManagers::LoopContextManager).to receive(:load_loop_context).and_return(true)
        allow(CloudAdapter::Storage).to receive(:read).and_return(Marshal.dump({}))
      end

      it 'returns a result hash with :should_break key' do
        result = orchestrator.execute

        expect(result).to be_a(Hash)
        expect(result).to have_key(:should_break)
      end

      it 'delegates to Workflow::IterationStrategies::ForEach' do
        expect(Workflow::IterationStrategies::ForEach).to receive(:new).and_call_original

        orchestrator.execute
      end
    end

    context 'when collection is blank (InvalidCollectionError)' do
      let(:base_context_manager) do
        Workflow::ContextManagers::WorkflowContextManager.new(
          flow_root: loop_node.event,
          workflow: main_workflow,
          evaluate_on: ticket
        )
      end

      let(:orchestrator) do
        Workflow::LoopOrchestrator.new(
          flow_root: loop_node.event,
          workflow: main_workflow,
          evaluate_on: ticket,
          doer: @performer,
          execution_job_id: test_execution_job_id,
          current_node: loop_node.wf_node,
          base_context_manager: base_context_manager
        )
      end

      before do
        ticket.instance_variable_set(:@workflow_meta,    {})
        ticket.instance_variable_set(:@loop_block_meta, {})
        allow_any_instance_of(Workflow::ContextManagers::LoopContextManager).to receive(:load_loop_context).and_return(true)
        allow_any_instance_of(Workflow::Services::CollectionFetcherService).to  receive(:resolve).and_return(nil)
      end

      it 're-raises InvalidCollectionError and logs COLLECTION_INVALID with node info' do
        expect { orchestrator.execute }.to raise_error(Workflow::Exceptions::Loop::InvalidCollectionError)

        expect(::Utils::TaggedLogger).to have_received(:info).with(
          a_string_matching(/COLLECTION_INVALID for node #{loop_node.wf_node}/), any_args
        )
      end

      it 'records :loop_invalid_collection action on base_context_manager before re-raising' do
        expect { orchestrator.execute }.to raise_error(Workflow::Exceptions::Loop::InvalidCollectionError)

        action = base_context_manager.actions_performed.find { |a| a[:name] == :loop_invalid_collection }
        expect(action).to         be_present
        expect(action[:value]).to eq(loop_node.label)
      end
    end
  end

  describe '#process_result' do
    let(:orchestrator) do
      Workflow::LoopOrchestrator.new(
        flow_root: loop_node.event,
        workflow: main_workflow,
        evaluate_on: ticket,
        execution_job_id: test_execution_job_id,
        current_node: loop_node.wf_node
      )
    end

    context 'when should_break is true' do
      it 'returns immediately without setting @parent_trigger_event_context or clearing context' do
        expect(orchestrator).not_to receive(:clear_loop_context_file)

        orchestrator.send(:process_result, { should_break: true, evaluate_on: ticket, next_iteration: false })

        expect(ticket.instance_variable_get(:@parent_trigger_event_context)).to be_nil
      end
    end

    context 'when should_break is false' do
      before { allow(orchestrator).to receive(:clear_loop_context_file) }

      it 'restores @parent_trigger_event_context from the LOOP_TRIGGER_EVENT_DATA Redis key' do
        orchestrator.send(:process_result, { should_break: false, evaluate_on: ticket, next_iteration: false })

        expect(ticket.instance_variable_get(:@parent_trigger_event_context))
          .to eq(trigger_parent_event_data.stringify_keys)
      end

      it 'calls clear_loop_context_file' do
        expect(orchestrator).to receive(:clear_loop_context_file)

        orchestrator.send(:process_result, { should_break: false, evaluate_on: ticket, next_iteration: false })
      end
    end
  end

  describe '#default_result' do
    let(:orchestrator) do
      Workflow::LoopOrchestrator.new(
        flow_root: loop_node.event,
        workflow: main_workflow,
        evaluate_on: ticket,
        execution_job_id: test_execution_job_id,
        current_node: loop_node.wf_node
      )
    end

    it 'returns { should_break: false, evaluate_on: ticket, next_iteration: false }' do
      result = orchestrator.send(:default_result)

      expect(result[:should_break]).to   eq(false)
      expect(result[:evaluate_on]).to    eq(ticket)
      expect(result[:next_iteration]).to eq(false)
    end
  end

  describe '#fetch_subflow_def_by_wf_node' do
    let(:orchestrator) do
      Workflow::LoopOrchestrator.new(
        flow_root: loop_node.event,
        workflow: main_workflow,
        evaluate_on: ticket,
        execution_job_id: test_execution_job_id,
        current_node: loop_node.wf_node
      )
    end

    it 'returns the correct [subflow_def, node_obj] pair' do
      subflow_def, node_obj = orchestrator.send(:fetch_subflow_def_by_wf_node)

      expect(node_obj).to    eq(loop_node)
      expect(subflow_def).to eq(loop_workflow.subflow_defs.first)
    end
  end

  describe '#fetch_subflow_def_by_mapping' do
    let(:orchestrator) do
      Workflow::LoopOrchestrator.new(
        flow_root: main_workflow.events.first,
        workflow: main_workflow,
        evaluate_on: ticket,
        execution_job_id: test_execution_job_id,
        current_node: nil
      )
    end

    it 'returns the correct [subflow_def, node_obj] pair via @loop_node_id' do
      subflow_def, node_obj = orchestrator.send(:fetch_subflow_def_by_mapping)

      expect(node_obj).to    eq(loop_node)
      expect(subflow_def).to eq(loop_workflow.subflow_defs.first)
    end
  end

  private

  def loop_trigger_event_data_key(execution_job_id, evaluate_on)
    Itil::RedisKeys::LOOP_TRIGGER_EVENT_DATA % {
      execution_job_id:  execution_job_id,
      evaluate_on_id:    evaluate_on.id,
      loop_node_id:      evaluate_on.instance_variable_get(:@loop_node_id),
      current_iteration: evaluate_on.instance_variable_get(:@current_iteration).to_i
    }
  end

  def create_test_workflow(name: Faker::Name.name, status: Workflow::STATES[:active], iteration_count: 2)
    sample_data = { id: (1..iteration_count).to_a }.to_json
    output_data = [
      {
        n: 'root', t: 0, p: '$', id: nil,
        c: [{
          'n' => 'id', 't' => 4, 'p' => '$.id', 'id' => 0,
          'c' => [{ 'n' => 'id_number', 't' => 4, 'p' => '$.id[*]', 'id' => 1, 'c' => [] }]
        }]
      }
    ]
    create_consolidated_workflow(
      name: name, description: '', status: status, position: nil,
      module_id: Workflow::WF_MODULES_LIST['ticket'],
      additional_config: { 1 => { c: '1', r: '1' }, 50_001 => { c: '2', r: '1' }, 85_001 => { c: '3', r: '1' } },
      workspace_id: Workspace.primary_workspace_display_id,
      events: [{
        wf_node: 1,
        data: {
          performer: { type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s },
          events: [{ name: 'ticket_action', value: 'create' }]
        },
        flow: { 1 => 50_001, 50_001 => 90_001 },
        label: 'Trigger Loop',
        workspace_id: Workspace.primary_workspace_display_id,
        nodes: [parser_hash(50_001, sample_data, 'Parser Node', 1, output_data)]
      }]
    )
  end

  def create_for_each_loop_block(name: Faker::Name.name, status: Workflow::STATES[:active])
    create_consolidated_subflow(
      name: name, description: '', status: status, position: nil,
      module_id: Workflow::WF_MODULES_LIST['ticket'],
      workflow_type: Workflow::TYPES[:loop_block],
      additional_config: {
        Workflow::SubflowDef::TYPES[:for_loop] => { c: '1', r: '1' },
        20_001 => { c: '2', r: '1' },
        40_001 => { c: '3', r: '1' }
      },
      workspace_id: Workspace.primary_workspace_display_id,
      subflow_defs: [{
        wf_node: Workflow::SubflowDef::TYPES[:for_loop],
        input_data: [], output_data: [],
        loop_data: {
          'evaluate_on' => '50001', 'parent_value' => '50001', 'parent_type' => 'parser',
          'name' => 'root.id.id_number', 'multilevel_key' => 'P1 - Parser',
          'multilevel_label' => 'P1 - Parser.root.id.id_number'
        },
        flow: { Workflow::SubflowDef::TYPES[:for_loop] => 20_001, 20_001 => { 1 => 40_001 } },
        nodes: [
          condition_hash(20_001, 'status', 'is', ::Ticket::TicketField::TicketStatus::CLOSED, 'Check if ticket is closed'),
          action_hash(40_001, 'ticket', 'Set impact high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
        ]
      }]
    )
  end

  def create_do_while_loop_block(name: Faker::Name.name, status: Workflow::STATES[:active])
    create_consolidated_subflow(
      name: name, description: '', status: status, position: nil,
      module_id: Workflow::WF_MODULES_LIST['ticket'],
      workflow_type: Workflow::TYPES[:loop_block],
      additional_config: {
        Workflow::SubflowDef::TYPES[:do_while_loop] => { c: '1', r: '1' },
        20_001 => { c: '2', r: '1' },
        40_001 => { c: '3', r: '1' }
      },
      workspace_id: Workspace.primary_workspace_display_id,
      subflow_defs: [{
        wf_node: Workflow::SubflowDef::TYPES[:do_while_loop],
        input_data: [], output_data: [],
        loop_data: {
          'evaluate_on' => '50001', 'parent_type' => 'parser',
          'name' => 'root.id.id_number', 'attempts' => 3, 'interval' => 5
        },
        flow: { Workflow::SubflowDef::TYPES[:do_while_loop] => 20_001, 20_001 => { 1 => 40_001 } },
        nodes: [
          condition_hash(20_001, 'status', 'is', ::Ticket::TicketField::TicketStatus::OPEN, 'Check if ticket is open'),
          action_hash(40_001, 'ticket', 'Set priority high', 'priority', TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])
        ]
      }]
    )
  end
end

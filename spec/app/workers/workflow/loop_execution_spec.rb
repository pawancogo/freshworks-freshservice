# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Loop Node Integration', type: :worker do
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
    @agent = add_agent(@account, name: Faker::Name.name, email: Faker::Internet.email, active: 1, role: 1, agent: 1, role_ids: [@account.roles.find_by(name: SpecConstants::ACCOUNT_ADMIN).id.to_s], ticket_permission: 1)
    @performer = @account.system_user_from_cache.make_current
  end

  before(:each) do
    # Enable required feature flags
    allow(Account).to receive(:current).and_return(@account)
    allow(@account).to receive(:workflow_feature_enabled?).and_return(true)
    Account.current.enable_er_wf_execution_job_id!
    Account.current.enable_er_subflows!
    Account.current.enable_er_wf_loop_node!
    Account.current.enable_wf_seamless_exe!
    Account.current.enable_er_wf_approval_group_ui_migration!
    Account.current.enable_parallel_approvals!
    Account.current.enable_er_nonblocking_approvals!
  end

  after(:all) do
    # Clean up feature flags
    Account.current.clear_er_wf_execution_job_id!
    Account.current.clear_er_subflows!
    Account.current.clear_er_wf_loop_node!
    Account.current.clear_wf_seamless_exe!
    Account.current.clear_er_wf_approval_group_ui_migration!
    Account.current.clear_parallel_approvals!
    Account.current.clear_er_nonblocking_approvals!

    Current.wf_jid = nil
    Account.current.workflows.destroy_all
    Current.wf_event_trigger_ids = nil
  end

  # =============================================================================
  # LOOP NODE CONFIGURATION AND EXECUTION TESTS
  # =============================================================================

  describe 'Loop Node Configuration and Execution' do
    # Shared test data
    let(:test_wf_jid) { SecureRandom.uuid }
    let(:test_execution_job_id) { SecureRandom.uuid }
    let(:iteration_count) { 2 } # Override in specific tests if needed

    # Core workflow objects - created fresh for each test
    let(:main_workflow) { create_test_workflow(iteration_count: iteration_count) }
    let(:loop_workflow) { create_loop_block }
    let(:ticket) { create_ticket }

    # Configured loop node - only created after workflows are set up
    let(:loop_node) do
      configure_subflow_node(main_workflow.events.first, loop_workflow, Workflow::WORKFLOW_CONSTANTS[:loop_block].begin)
      main_workflow.nodes.last
    end

    before do
      allow(Current).to receive(:wf_jid).and_return(test_wf_jid)
      allow(BaseRedis).to receive(:get_key).and_call_original
      allow(BaseRedis).to receive(:set_key).and_call_original
      allow(BaseRedis).to receive(:remove_key).and_call_original
    end

    # -------------------------------------------------------------------------
    # Basic Configuration Tests
    # -------------------------------------------------------------------------

    context 'when configuring loop node' do
      it 'should properly configure loop node with all required components' do
        expect(loop_node).to be_present
        expect(loop_node.wf_node).to be_between(Workflow::WORKFLOW_CONSTANTS[:loop_block].first, Workflow::WORKFLOW_CONSTANTS[:loop_block].last)
        expect(loop_node.label).to eq(loop_workflow.name)
        expect(loop_node.data).to include(:mappings)
        expect(loop_node.node_mapping).to be_present
        expect(loop_node.node_mapping.subflow_id).to eq(loop_workflow.id)
      end

      it 'should configure loop workflow with correct type and subflow definition' do
        loop_node # Trigger loop node creation

        expect(loop_workflow.workflow_type).to eq(Workflow::TYPES[:loop_block])
        expect(loop_workflow.subflow_defs.count).to eq(1)

        subflow_def = loop_workflow.subflow_defs.first
        subflow_def.reload
        expect(subflow_def.wf_node).to eq(Workflow::SubflowDef::TYPES[:for_loop])
        expect(subflow_def.loop_data).to be_present
        expect(subflow_def.loop_data['parent_type']).to eq('parser')
        expect(subflow_def.loop_data['evaluate_on']).to eq('50001')
      end

      it 'should initialize LoopOrchestrator with correct configuration' do
        orchestrator = Workflow::LoopOrchestrator.new(
          flow_root: loop_node.event,
          workflow: main_workflow,
          evaluate_on: ticket,
          doer: @performer,
          execution_job_id: test_execution_job_id,
          current_node: loop_node.wf_node,
          base_context_manager: nil
        )

        expect(orchestrator).to be_present
        expect(orchestrator.current_node).to eq(loop_node.wf_node)
        expect(orchestrator.execution_job_id).to eq(test_execution_job_id)
        expect(orchestrator.workflow).to eq(main_workflow)

        subflow_def = loop_workflow.subflow_defs.first
        strategy_type = orchestrator.send(:infer_strategy_type, subflow_def)
        expect(strategy_type).to eq(:for_each)
      end
    end

    # -------------------------------------------------------------------------
    # Iteration Count Tests
    # -------------------------------------------------------------------------

    context 'when configuring different iteration counts' do
      context 'with 5 iterations' do
        let(:iteration_count) { 5 }

        it 'should configure parser with array of 5 elements' do
          loop_node # Trigger setup

          parser_node = main_workflow.nodes.find { |n| n.wf_node == 50001 }
          parsed_data = JSON.parse(parser_node.data[:source])
          expect(parsed_data['id']).to eq([1, 2, 3, 4, 5])
        end

        it 'should configure loop to iterate over all 5 elements' do
          loop_node # Trigger setup

          subflow_def = loop_workflow.subflow_defs.first
          expect(subflow_def.loop_data['name']).to eq('root.id.id_number')
          expect(subflow_def.loop_data['parent_type']).to eq('parser')

          # The loop will iterate 5 times - once for each array element
          parser_node = main_workflow.nodes.find { |n| n.wf_node == 50001 }
          parsed_data = JSON.parse(parser_node.data[:source])
          expect(parsed_data['id'].count).to eq(5)
        end
      end

      context 'with 10 iterations' do
        let(:iteration_count) { 10 }

        it 'should configure parser with array of 10 elements' do
          loop_node # Trigger setup

          parser_node = main_workflow.nodes.find { |n| n.wf_node == 50001 }
          parsed_data = JSON.parse(parser_node.data[:source])
          expect(parsed_data['id']).to eq((1..10).to_a)
          expect(parsed_data['id'].count).to eq(10)
        end
      end
    end

    # -------------------------------------------------------------------------
    # Context Manager Tests
    # -------------------------------------------------------------------------

    describe 'Loop Cases' do
      let(:test_execution_job_id) { SecureRandom.uuid }
      let(:iteration_count) { 3 }

      let(:main_workflow) { create_test_workflow(iteration_count: iteration_count) }
      let(:loop_workflow) { create_loop_block }
      let(:ticket) { create_ticket }

      let(:loop_node) do
        configure_subflow_node(main_workflow.events.first, loop_workflow,
                               Workflow::WORKFLOW_CONSTANTS[:loop_block].begin)
        main_workflow.nodes.last
      end

      let(:flow_root) { loop_workflow.subflow_defs.first }
      let(:context_manager) do
        Workflow::ContextManagers::LoopContextManager.new(
          flow_root: flow_root,
          workflow: loop_workflow,
          evaluate_on: ticket,
          execution_job_id: test_execution_job_id
        )
      end

      before do
        allow(Account).to receive(:current).and_return(@account)
        allow(@account).to receive(:workflow_feature_enabled?).and_return(true)
        Account.current.enable_er_wf_execution_job_id!
        Account.current.enable_er_subflows!
        Account.current.enable_er_wf_loop_node!
        allow(::Utils::TaggedLogger).to receive(:info)
        trigger_parent_event_data = {
          event_id: loop_node.id,
          current_node: 85_001,
          flow_root_class: loop_node.event.class.name
        }
        BaseRedis.set_key(get_trigger_event_data_key(test_execution_job_id, ticket), trigger_parent_event_data.to_json)
      end

      after do
        Account.current.clear_er_wf_execution_job_id!
        Account.current.clear_er_subflows!
        Account.current.clear_er_wf_loop_node!
      end

      context 'For Each' do
        let(:for_each_strategy) do
          Workflow::IterationStrategies::ForEach.new(
            flow_root: flow_root,
            workflow: loop_workflow,
            evaluate_on: ticket,
            doer: nil,
            execution_job_id: test_execution_job_id,
            subflow_def: flow_root,
            node: loop_node,
            context_manager: context_manager,
            base_context_manager: nil,
            collection: { '0' => { 'value' => 1 }, '1' => { 'value' => 2 }, '2' => { 'value' => 3 } }
          )
        end

        it 'sets @total_iteration, @current_iteration, and @next_iteration on evaluate_on (ticket)' do
          for_each_strategy.send(:set_iteration_vars, 3, 0)

          expect(ticket.instance_variable_get(:@total_iteration)).to eq(3)
          expect(ticket.instance_variable_get(:@current_iteration)).to eq(0)
          expect(ticket.instance_variable_get(:@next_iteration)).to eq(true)
        end

        it 'sets next_iteration to false when total is 1 and current is 0' do
          for_each_strategy.send(:set_iteration_vars, 1, 0)

          expect(ticket.instance_variable_get(:@total_iteration)).to eq(1)
          expect(ticket.instance_variable_get(:@current_iteration)).to eq(0)
          expect(ticket.instance_variable_get(:@next_iteration)).to eq(false)
        end
      end

      context 'Do while' do
        let(:do_while_strategy) do
          Workflow::IterationStrategies::DoWhile.new(
            flow_root: flow_root,
            workflow: loop_workflow,
            evaluate_on: ticket,
            doer: nil,
            execution_job_id: test_execution_job_id,
            subflow_def: flow_root,
            node: loop_node,
            context_manager: context_manager,
            base_context_manager: nil,
            collection: { '0' => { 'value' => 1 }, '1' => { 'value' => 2 }, '2' => { 'value' => 3 } }
          )
        end

        it 'sets @total_iteration, @current_iteration, and @next_iteration on evaluate_on (ticket)' do
          do_while_strategy.send(:set_iteration_vars, 3)

          expect(ticket.instance_variable_get(:@total_iteration)).to eq(50)
          expect(ticket.instance_variable_get(:@current_iteration)).to eq(3)
          expect(ticket.instance_variable_get(:@next_iteration)).to eq(true)
        end

        it 'sets next_iteration to false' do
          do_while_strategy.send(:set_iteration_vars, 49)

          expect(ticket.instance_variable_get(:@total_iteration)).to eq(50)
          expect(ticket.instance_variable_get(:@current_iteration)).to eq(49)
          expect(ticket.instance_variable_get(:@next_iteration)).to eq(false)
        end
      end
    end

    context 'when managing loop context' do
      let(:context_manager) do
        Workflow::ContextManagers::LoopContextManager.new(
          flow_root: loop_node.event,
          workflow: loop_node.workflow,
          evaluate_on: ticket,
          execution_job_id: test_execution_job_id
        )
      end

      before do
        # Setup ticket with loop metadata
        ticket.instance_variable_set(:@loop_node_id, loop_node.id)
        ticket.instance_variable_set(:@current_iteration, 0)

        # Setup Redis key for trigger event data
        trigger_parent_event_data = {
          event_id: loop_node.id,
          current_node: 85001,
          flow_root_class: loop_node.event.class.name
        }
        BaseRedis.set_key(get_trigger_event_data_key(test_execution_job_id, ticket), trigger_parent_event_data.to_json)
      end

      it 'should properly initialize loop context manager' do
        expect(context_manager).to be_present
        expect(context_manager.flow_root).to eq(loop_node.event)
        expect(context_manager.workflow).to eq(loop_node.workflow)
        expect(context_manager.evaluate_on).to eq(ticket)
        expect(context_manager.execution_job_id).to eq(test_execution_job_id)
      end

      it 'should add action performed for loop iterations' do
        subflow_execution_id = "90001_#{Time.current.to_i}_#{SecureRandom.hex(4)}"

        context_manager.add_action_performed({
          name: :subflow_executed,
          subflow_execution_id: subflow_execution_id,
          subflow_node: 90001,
          counter: 1
        })

        expect(context_manager.actions_performed).to be_present
        expect(context_manager.actions_performed.first[:name]).to eq(:subflow_executed)
        expect(context_manager.actions_performed.first[:counter]).to eq(1)
      end

      it 'should generate loop meta changes with proper structure' do
        subflow_execution_id = "90001_#{Time.current.to_i}_#{SecureRandom.hex(4)}"

        # Setup subflow changes on ticket
        subflow_changes = {
          subflow_execution_id => {
            rule: {
              id: 5,
              name: 'test',
              properties: {
                current_event_name: 'Hidden Event Processing',
                subflow_info: {
                  workflow_id: 5,
                  workflow_name: 'test',
                  execution_id: subflow_execution_id
                }
              },
              meta: {
                approval_as_leaf: true
              },
              changes: {
                hidden_event_processed: { from: false, to: true },
                event_type: { from: nil, to: 'timer_expiration' },
                processing_timestamp: { from: nil, to: Time.current.iso8601 }
              }
            }
          }
        }
        ticket.instance_variable_set(:@subflow_system_changes, subflow_changes)
        ticket.instance_variable_set(:@has_subflow_changes, true)

        # Add action performed
        context_manager.add_action_performed({
          name: :subflow_executed,
          subflow_execution_id: subflow_execution_id,
          subflow_node: 90001,
          counter: 1
        })

        # Test loop meta changes generation
        result = context_manager.send(:loop_meta_changes, ticket)
        expect(result).to be_eql({ subflow: { sf_approval_as_leaf: true } })
      end
    end

    # -------------------------------------------------------------------------
    # Error Handling Tests - InvalidCollectionError
    # -------------------------------------------------------------------------

    context 'when collection is invalid' do
      let(:base_context_manager) do
        Workflow::ContextManagers::WorkflowContextManager.new(
          flow_root: loop_node.event,
          workflow: main_workflow,
          evaluate_on: ticket
        )
      end

      before do
        allow(Rails.logger).to receive(:info)
      end

      it 'should process data for activity' do
        base_context_manager.add_action_performed({ name: :loop_invalid_collection, value: 'Rspec' })
        base_context_manager.collect_action_changes
        changes = ticket.instance_variable_get(:@central_changes)[:system_changes].first[:changes]
        expect(changes).to be_eql({ loop_invalid_collection: { args: 'Rspec' } })
      end

      it 'should handle InvalidCollectionError and log appropriately' do
        orchestrator = Workflow::LoopOrchestrator.new(
          flow_root: loop_node.event,
          workflow: main_workflow,
          evaluate_on: ticket,
          doer: @performer,
          execution_job_id: test_execution_job_id,
          current_node: loop_node.wf_node,
          base_context_manager: base_context_manager
        )

        allow_any_instance_of(Workflow::Services::CollectionFetcherService).to receive(:fetch).and_return(nil)
        allow_any_instance_of(Workflow::ContextManagers::LoopContextManager).to receive(:load_loop_context).and_return(true)

        expect { orchestrator.execute }.to raise_error(Workflow::Exceptions::Loop::InvalidCollectionError)

        expect(Rails.logger).to have_received(:info).with(
          a_string_matching(/COLLECTION_INVALID for node #{loop_node.wf_node}/)
        )

        expect(base_context_manager.actions_performed).to be_present
        action = base_context_manager.actions_performed.find { |a| a[:name] == :loop_invalid_collection }
        expect(action).to be_present
        expect(action[:value]).to eq(loop_node.label)
      end

      it 'should find the correct node when InvalidCollectionError occurs' do
        # Create orchestrator
        orchestrator = Workflow::LoopOrchestrator.new(
          flow_root: loop_node.event,
          workflow: main_workflow,
          evaluate_on: ticket,
          doer: @performer,
          execution_job_id: test_execution_job_id,
          current_node: loop_node.wf_node,
          base_context_manager: base_context_manager
        )

        # Mock execute_strategy to raise InvalidCollectionError
        error_message = 'Unsupported collection type: String'
        error = Workflow::Exceptions::Loop::InvalidCollectionError.new(error_message)
        allow(orchestrator).to receive(:execute_strategy).and_raise(error)

        # Execute and capture the error
        expect { orchestrator.execute }.to raise_error(Workflow::Exceptions::Loop::InvalidCollectionError) do |caught_error|
          expect(caught_error.message).to eq(error_message)
        end

        # Verify the node lookup happened correctly (line 100)
        found_node = loop_node.event.nodes.find_by(wf_node: loop_node.wf_node)
        expect(found_node).to eq(loop_node)
        expect(found_node.label).to eq(loop_workflow.name)
      end
    end
  end

  # =============================================================================
  # LOOP PASS-THROUGH SERVICE EXECUTION TESTS
  # =============================================================================

  describe 'Workflow::LoopPassThroughService' do
    let(:test_execution_job_id) { SecureRandom.uuid }
    let(:iteration_count) { 3 }

    # Create actual workflows
    let(:main_workflow) { create_test_workflow(iteration_count: iteration_count) }
    let(:loop_workflow) { create_loop_block_with_action }
    let(:ticket) { create_ticket }

    # Configure loop node
    let(:loop_node) do
      configure_subflow_node(main_workflow.events.first, loop_workflow, Workflow::WORKFLOW_CONSTANTS[:loop_block].begin)
      main_workflow.nodes.last
    end

    let(:trigger_parent_event_data) do
      {
        event_id: loop_node.event.id,
        current_node: 85001,
        flow_root_class: loop_node.event.class.name
      }
    end

    before do
      # Setup execution context
      ticket.instance_variable_set(:@loop_node_id, loop_node.id)
      ticket.instance_variable_set(:@current_iteration, 0)
      ticket.instance_variable_set(:@total_iteration, iteration_count)
      ticket.instance_variable_set(:@current_loop_execution_id, test_execution_job_id)
      BaseRedis.set_key(get_trigger_event_data_key(test_execution_job_id, ticket), trigger_parent_event_data.to_json)
    end

    describe '#initialize' do
      it 'should initialize with correct parameters and setup execution context' do
        loop_workflow.reload
        flow_root = loop_workflow.subflow_defs.first

        context_manager = Workflow::ContextManagers::LoopContextManager.new(
          flow_root: flow_root,
          workflow: loop_workflow,
          evaluate_on: ticket,
          execution_job_id: test_execution_job_id
        )

        first_node = loop_workflow.subflow_defs.first.nodes.first
        next_node_meta = { next_node: first_node.wf_node }

        service = Workflow::LoopPassThroughService.new(
          flow_root: flow_root,
          workflow: loop_workflow,
          evaluate_on: ticket,
          doer: @performer,
          execution_job_id: test_execution_job_id,
          context_manager: context_manager,
          next_node_meta: next_node_meta,
          iterator_type: :for_each
        )

        expect(service.execution_job_id).to eq(test_execution_job_id)
        expect(service.next_node_meta).to eq(next_node_meta)
        expect(service.iterator_type).to eq(:for_each)
        expect(service.workflow).to eq(loop_workflow)
        expect(service.evaluate_on).to eq(ticket)
      end

      it 'should raise exception when execution_job_id is nil' do
        loop_workflow.reload
        flow_root = loop_workflow.subflow_defs.first

        expect do
          Workflow::LoopPassThroughService.new(
            flow_root: flow_root,
            workflow: loop_workflow,
            evaluate_on: ticket,
            doer: @performer,
            execution_job_id: nil,
            context_manager: double('context_manager'),
            next_node_meta: {},
            iterator_type: :for_each
          )
        end.to raise_error(Workflow::Exceptions::Loop::JidException, 'execution_job_id is required')
      end
    end

    describe 'iteration flag management' do
      it 'should correctly set iteration flags for first iteration' do
        ticket.instance_variable_set(:@current_iteration, 0)
        ticket.instance_variable_set(:@total_iteration, 3)

        loop_workflow.reload
        flow_root = loop_workflow.subflow_defs.first
        context_manager = Workflow::ContextManagers::LoopContextManager.new(
          flow_root: flow_root,
          workflow: loop_workflow,
          evaluate_on: ticket,
          execution_job_id: test_execution_job_id
        )

        service = Workflow::LoopPassThroughService.new(
          flow_root: flow_root,
          workflow: loop_workflow,
          evaluate_on: ticket,
          doer: @performer,
          execution_job_id: test_execution_job_id,
          context_manager: context_manager,
          next_node_meta: {},
          iterator_type: :for_each
        )

        # Call private method to test iteration logic
        service.send(:set_iteration_flags)

        # Should have next iteration (0 < 2)
        expect(ticket.instance_variable_get(:@next_iteration)).to eq(true)
      end

      it 'should correctly set iteration flags for last iteration' do
        # Setup for last iteration (index 2 out of 3 total, so indices 0, 1, 2)
        ticket.instance_variable_set(:@current_iteration, 2)
        ticket.instance_variable_set(:@total_iteration, 3)

        # Set up Redis key for this iteration
        trigger_parent_event_data = {
          event_id: loop_node.id,
          current_node: 85001,
          flow_root_class: loop_node.event.class.name
        }
        BaseRedis.set_key(get_trigger_event_data_key(test_execution_job_id, ticket), trigger_parent_event_data.to_json)

        loop_workflow.reload
        flow_root = loop_workflow.subflow_defs.first
        context_manager = Workflow::ContextManagers::LoopContextManager.new(
          flow_root: flow_root,
          workflow: loop_workflow,
          evaluate_on: ticket,
          execution_job_id: test_execution_job_id
        )

        service = Workflow::LoopPassThroughService.new(
          flow_root: flow_root,
          workflow: loop_workflow,
          evaluate_on: ticket,
          doer: @performer,
          execution_job_id: test_execution_job_id,
          context_manager: context_manager,
          next_node_meta: {},
          iterator_type: :for_each
        )

        # Call private method to test iteration logic
        service.send(:set_iteration_flags)

        # Should not have next iteration (2 is not < 2)
        expect(ticket.instance_variable_get(:@next_iteration)).to eq(false)
      end
    end

    describe 'context and meta management' do
      it 'should add flag workflow ends when hidden event encounterd' do
        service = Workflow::WorkflowPassThroughService.new(
          flow_root: main_workflow.events.first,
          workflow: main_workflow,
          evaluate_on: ticket,
          doer: @performer
        )

        allow(service).to receive(:execute_loop).and_return({ should_break: true, evaluate_on: ticket })
        allow_any_instance_of(Workflow::ContextManagers::WorkflowContextManager).to receive(:store_parent_workflow_context).and_return(true)
        service.instance_variable_set(:@current_node, 85001)

        expect(service.context_manager.instance_variable_get(:@hidden_node_encountered)).to be_nil
        expect(service.context_manager.instance_variable_get(:@pop_workflow_ends)).to be_nil

        service.send(:execute_workflow_nodes, :loop_block)

        expect(service.context_manager.instance_variable_get(:@hidden_node_encountered)).to be_truthy
        expect(service.context_manager.instance_variable_get(:@pop_workflow_ends)).to be_truthy
      end

      it 'should properly track loop execution metadata - when iteration completed' do
        loop_workflow.reload
        flow_root = loop_workflow.subflow_defs.first

        context_manager = Workflow::ContextManagers::LoopContextManager.new(
          flow_root: flow_root,
          workflow: loop_workflow,
          evaluate_on: ticket,
          execution_job_id: test_execution_job_id
        )

        service = Workflow::LoopPassThroughService.new(
          flow_root: flow_root,
          workflow: loop_workflow,
          evaluate_on: ticket,
          doer: @performer,
          execution_job_id: test_execution_job_id,
          context_manager: context_manager,
          next_node_meta: {},
          iterator_type: :for_each
        )

        # Verify service has access to context manager
        ticket.instance_variable_set(:@current_iteration, 2)
        BaseRedis.set_key(get_trigger_event_data_key(test_execution_job_id, ticket), trigger_parent_event_data.to_json)
        expect(service.instance_variable_get(:@context_manager)).to eq(context_manager)
        expect(service.instance_variable_get(:@context_manager).execution_job_id).to eq(test_execution_job_id)
        allow(CloudAdapter::Storage).to receive(:read).and_return(Marshal.dump({ 'data' => 'value' }))
        service.execute
        system_changes = ticket.instance_variable_get(:@loop_system_changes)[ticket.instance_variable_get(:@current_loop_execution_id)]
        expect(system_changes.dig(:rule, :properties, :loop_info, :iteration_start)).to be_truthy
        expect(system_changes.dig(:rule, :properties, :loop_info, :iteration_end)).to be_truthy

        ticket.workflow_approval_info = {}
        context_manager.meta[:iteration_end] = false
        expect(context_manager.meta[:iteration_end]).to be_falsey
        service.send(:determine_should_break, false)
        expect(context_manager.meta[:iteration_end]).to be_truthy
      end

      it 'should properly track loop execution metadata - when iteration not completed' do
        loop_workflow.reload
        flow_root = loop_workflow.subflow_defs.first

        context_manager = Workflow::ContextManagers::LoopContextManager.new(
          flow_root: flow_root,
          workflow: loop_workflow,
          evaluate_on: ticket,
          execution_job_id: test_execution_job_id
        )

        service = Workflow::LoopPassThroughService.new(
          flow_root: flow_root,
          workflow: loop_workflow,
          evaluate_on: ticket,
          doer: @performer,
          execution_job_id: test_execution_job_id,
          context_manager: context_manager,
          next_node_meta: {},
          iterator_type: :for_each
        )

        # Verify service has access to context manager
        BaseRedis.set_key(get_trigger_event_data_key(test_execution_job_id, ticket), trigger_parent_event_data.to_json)
        expect(service.instance_variable_get(:@context_manager)).to eq(context_manager)
        expect(service.instance_variable_get(:@context_manager).execution_job_id).to eq(test_execution_job_id)
        allow(CloudAdapter::Storage).to receive(:read).and_return(Marshal.dump({ 'data' => 'value' }))
        service.execute
        system_changes = ticket.instance_variable_get(:@loop_system_changes)[ticket.instance_variable_get(:@current_loop_execution_id)]
        expect(system_changes.dig(:rule, :properties, :loop_info, :iteration_start)).to be_truthy
        expect(system_changes.dig(:rule, :properties, :loop_info, :iteration_end)).to be_falsey

        ticket.workflow_approval_info = {}
        context_manager.meta[:iteration_end] = false
        expect(context_manager.meta[:iteration_end]).to be_falsey
        service.send(:determine_should_break, false)
        expect(context_manager.meta[:iteration_end]).to be_falsey
      end
    end
  end

  # =============================================================================
  # HELPER METHODS - Workflow Configuration
  # =============================================================================

  private

  def get_trigger_event_data_key(execution_job_id, evaluate_on)
    Itil::RedisKeys::LOOP_TRIGGER_EVENT_DATA % {
      execution_job_id: execution_job_id,
      evaluate_on_id: evaluate_on.id,
      loop_node_id: evaluate_on.instance_variable_get(:@loop_node_id),
      current_iteration: evaluate_on.instance_variable_get(:@current_iteration).to_i
    }
  end

  # Creates a test workflow with parser node that outputs an array for loop iteration
  # @param iteration_count [Integer] Number of elements in the array (controls loop iterations)
  # @note The array size in sample_data directly controls loop iteration count
  #       e.g., iteration_count: 2 creates [1, 2] = 2 iterations
  #             iteration_count: 5 creates [1, 2, 3, 4, 5] = 5 iterations
  def create_test_workflow(name: Faker::Name.name, status: Workflow::STATES[:active], iteration_count: 2)
    sample_data = { id: (1..iteration_count).to_a }.to_json
    output_data = [
      {
        n: 'root', t: 0, p: '$', id: nil,
        c: [
          {
            'n' => 'id', 't' => 4, 'p' => '$.id', 'id' => 0,
            'c' => [
              {
                'n' => 'id_number', 't' => 4,
                'p' => '$.id[*]',
                'id' => 1, 'c' => []
              }
            ]
          }
        ]
      }
    ]
    workflow_hash = {
      name: name,
      description: '',
      status: status,
      position: nil,
      module_id: Workflow::WF_MODULES_LIST['ticket'],
      additional_config: {
        1 => { c: '1', r: '1' },
        50_001 => { c: '2', r: '1' },
        85_001 => { c: '3', r: '1' }
      },
      workspace_id: Workspace.primary_workspace_display_id,
      events: [
        {
          wf_node: 1,
          data: {
            performer: { type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s },
            events: [{ name: 'ticket_action', value: 'create' }]
          },
          flow: { 1 => 50001, 50001 => 90_001 },
          label: 'Trigger Subflow',
          workspace_id: Workspace.primary_workspace_display_id,
          nodes: [
            parser_hash(50001, sample_data, Faker::Lorem.sentence(word_count: 1), 1, output_data)
          ]
        }
      ]
    }
    create_consolidated_workflow(workflow_hash)
  end

  # Creates a loop block workflow with for-each loop configuration
  def create_loop_block(name: Faker::Name.name, status: Workflow::STATES[:active])
    workflow_hash = {
      name: name,
      description: '',
      status: status,
      position: nil,
      module_id: Workflow::WF_MODULES_LIST['ticket'],
      workflow_type: 4,
      additional_config: {
        11001 => { c: '1', r: '1' },
        20_001 => { c: '2', r: '1' },
        40_001 => { c: '3', r: '1' }
      },
      workspace_id: Workspace.primary_workspace_display_id,
      subflow_defs: [
        {
          wf_node: Workflow::SubflowDef::TYPES[:for_loop],
          input_data: [],
          output_data: [],
          loop_data: {
            'evaluate_on' => '50001',
            'multilevel_key' => 'P1 - Parser',
            'parent_value' => '50001',
            'parent_type' => 'parser',
            'name' => 'root.id.id_number',
            'multilevel_label' => 'P1 - Parser.root.id.id_number'
          },
          flow: {
            Workflow::SubflowDef::TYPES[:for_loop] => 20_001,
            20_001 => { 1 => 40_001 }
          },
          nodes: [
            condition_hash(
              20_001, 'status', 'is',
              ::Ticket::TicketField::TicketStatus::CLOSED,
              'Check if ticket is closed'
            ),
            action_hash(
              40_001, 'ticket',
              'set impact as high', 'impact',
              TicketConstants::IMPACT_KEYS_BY_TOKEN[:high]
            )
          ]
        }
      ]
    }
    create_consolidated_subflow(workflow_hash)
  end

  # Creates a loop block workflow with a simple action node for pass-through testing
  def create_loop_block_with_action(name: Faker::Name.name, status: Workflow::STATES[:active])
    workflow_hash = {
      name: name,
      description: '',
      status: status,
      position: nil,
      module_id: Workflow::WF_MODULES_LIST['ticket'],
      workflow_type: 4,
      additional_config: {
        11001 => { c: '1', r: '1' },
        40_001 => { c: '2', r: '1' }
      },
      workspace_id: Workspace.primary_workspace_display_id,
      subflow_defs: [
        {
          wf_node: Workflow::SubflowDef::TYPES[:for_loop],
          input_data: [],
          output_data: [],
          loop_data: {
            'evaluate_on' => '50001',
            'multilevel_key' => 'P1 - Parser',
            'parent_value' => '50001',
            'parent_type' => 'parser',
            'name' => 'root.id.id_number',
            'multilevel_label' => 'P1 - Parser.root.id.id_number'
          },
          flow: {
            Workflow::SubflowDef::TYPES[:for_loop] => 40_001
          },
          nodes: [
            action_hash(
              40_001, 'ticket',
              'Update ticket priority', 'priority',
              TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]
            )
          ]
        }
      ]
    }
    create_consolidated_subflow(workflow_hash)
  end
end

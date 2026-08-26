# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Workflow::ContextManagers::WorkflowContextManager, type: :worker do
  include TicketHelper
  include Itil::ChangeHelper
  include Itil::ProblemHelper
  include Itil::ItilModuleHelper
  include WorkflowsHelper
  include UsersHelper
  include Workflow::FunctionalDataUtil
  include WorkflowV2ExecutionHelper

  let(:module_id) { Workflow::WF_MODULES_LIST['ticket'] }
  let(:current_user) { @account.agents.first.user }

  before_all do
    @account = @account.make_current
    ActsAsTenant.current_tenant = @account
    @agent = add_agent(@account, name: Faker::Name.name, email: Faker::Internet.email, active: 1, role: 1, agent: 1, role_ids: [@account.roles.find_by(name: SpecConstants::ACCOUNT_ADMIN).id.to_s], ticket_permission: 1)
    @performer = @account.system_user_from_cache
  end

  before(:each) do
    # Stub account methods
    allow(Account).to receive(:current).and_return(@account)
    allow(@account).to receive(:workflow_feature_enabled?).and_return(true)
    # Mock User.current for workflow operations
    allow(User).to receive(:current).and_return(current_user)
    Account.current.enable_er_wf_execution_job_id!
    Account.current.enable_er_subflows!
    Account.current.enable_wf_seamless_exe!
    Account.current.enable_er_wf_approval_group_ui_migration!
    Account.current.enable_parallel_approvals!
  end

  after(:all) do
    Account.current.clear_er_wf_execution_job_id!
    Account.current.clear_er_subflows!
    Account.current.clear_wf_seamless_exe!
    Account.current.clear_er_wf_approval_group_ui_migration!
    Account.current.clear_parallel_approvals!

    Current.wf_jid = nil
    Account.current.workflows.destroy_all
  end

  # =============================================================================
  # CORE CONTEXT MANAGEMENT FUNCTIONALITY
  # =============================================================================

  describe 'Initialization and Core Setup' do
    let(:workflow) { create_simple_workflow }
    let(:ticket) { create_ticket }
    let(:context_manager) do
      Workflow::ContextManagers::WorkflowContextManager.new(
        flow_root: workflow.events.first,
        workflow: workflow,
        evaluate_on: ticket
      )
    end

    describe '#initialize' do
      it 'should initialize with correct workflow context and clean state' do
        expect(context_manager.flow_root).to eq(workflow.events.first)
        expect(context_manager.workflow).to eq(workflow)
        expect(context_manager.evaluate_on).to eq(ticket)
        expect(context_manager.action_changes).to eq({})
        expect(context_manager.actions_performed).to eq([])
        expect(context_manager.instance_variable_get(:@action_failed)).to be_falsey
      end
    end

    describe 'object type support validation' do
      it 'should support Helpdesk::Ticket objects' do
        expect(context_manager.send(:track_changes?, ticket)).to be_truthy
      end

      it 'should support Itil::ItTask objects with supported taskable types' do
        task = double('task')
        allow(task).to receive(:is_a?).and_return(false) # Default response
        allow(task).to receive(:is_a?).with(Itil::ItTask).and_return(true)

        # Test supported taskable types
        %w[Helpdesk::Ticket Itil::Change Itil::Problem].each do |taskable_type|
          allow(task).to receive(:taskable_type).and_return(taskable_type)
          expect(context_manager.send(:track_changes?, task)).to be_truthy
        end
      end

      it 'should support CMDB::ConfigItem objects' do
        config_item = double('config_item')
        allow(config_item).to receive(:is_a?).and_return(false) # Default response
        allow(config_item).to receive(:is_a?).with(Cmdb::ConfigItem).and_return(true)
        expect(context_manager.send(:track_changes?, config_item)).to be_truthy
      end

      it 'should not support unsupported object types' do
        unsupported = double('unsupported')
        allow(unsupported).to receive(:is_a?).and_return(false)
        expect(context_manager.send(:track_changes?, unsupported)).to be_falsey
      end
    end
  end

  # =============================================================================
  # ACTION TRACKING AND CHANGE ACCUMULATION
  # =============================================================================

  describe 'Action and Change Tracking' do
    let(:workflow) { create_simple_workflow }
    let(:ticket) { create_ticket }
    let(:context_manager) do
      Workflow::ContextManagers::WorkflowContextManager.new(
        flow_root: workflow.events.first,
        workflow: workflow,
        evaluate_on: ticket
      )
    end

    describe 'action tracking during workflow execution' do
      it 'should track multiple actions performed sequentially' do
        action1 = { name: :update_field, field: 'priority', old_value: 'low', new_value: 'high' }
        action2 = { name: :send_notification, recipient: 'agent@example.com' }
        action3 = { name: :add_note, content: 'Workflow updated ticket' }

        context_manager.add_action_performed(action1)
        context_manager.add_action_performed(action2)
        context_manager.add_action_performed(action3)

        expect(context_manager.actions_performed).to include(action1, action2, action3)
        expect(context_manager.actions_performed.count).to eq(3)
      end

      it 'should accumulate changes with proper data structure handling' do
        # Single change
        change1 = { field: 'priority', old_value: 'low', new_value: 'high' }
        context_manager.add_action_change('priority_update', change1)
        expect(context_manager.action_changes['priority_update']).to eq([change1])

        # Array of changes
        batch_changes = [
          { field: 'status', old_value: 'open', new_value: 'pending' },
          { field: 'assignee', old_value: nil, new_value: 'agent_123' }
        ]
        context_manager.add_action_change('field_updates', batch_changes)
        expect(context_manager.action_changes['field_updates']).to eq(batch_changes)

        # Appending to existing changes
        additional_change = { field: 'priority', old_value: 'high', new_value: 'urgent' }
        context_manager.add_action_change('priority_update', additional_change)
        expect(context_manager.action_changes['priority_update']).to eq([change1, additional_change])
      end

      it 'should handle array concatenation correctly for cumulative changes' do
        changes_batch1 = [
          { field: 'tags', action: 'add', value: 'urgent' },
          { field: 'tags', action: 'add', value: 'escalated' }
        ]
        changes_batch2 = [
          { field: 'tags', action: 'remove', value: 'normal' }
        ]

        context_manager.add_action_change('tag_changes', changes_batch1)
        context_manager.add_action_change('tag_changes', changes_batch2)

        expect(context_manager.action_changes['tag_changes']).to eq(changes_batch1 + changes_batch2)
      end
    end

    describe 'action failure state management' do
      it 'should properly track action failure state transitions' do
        expect(context_manager.instance_variable_get(:@action_failed)).to be_falsey

        context_manager.set_action_failed(true)
        expect(context_manager.instance_variable_get(:@action_failed)).to be_truthy

        context_manager.set_action_failed(false)
        expect(context_manager.instance_variable_get(:@action_failed)).to be_falsey
      end

      it 'should determine when to clear failed actions based on event matching' do
        next_event = double('next_event', id: 12345)
        context_manager.instance_variable_set(:@action_failed, true)
        context_manager.instance_variable_set(:@next_event, next_event)

        # Should clear when event IDs match and action failed
        ticket.wf_event_id = 12345
        expect(context_manager.send(:should_clear_failed_action?)).to be_truthy

        # Should not clear if action didn't fail
        context_manager.set_action_failed(false)
        expect(context_manager.send(:should_clear_failed_action?)).to be_falsey

        # Should not clear if event IDs don't match
        context_manager.set_action_failed(true)
        ticket.wf_event_id = 99999
        expect(context_manager.send(:should_clear_failed_action?)).to be_falsey
      end
    end
  end

  # =============================================================================
  # SYSTEM CHANGES GENERATION
  # =============================================================================

  describe 'System Changes Generation' do
    let(:workflow) { create_simple_workflow }
    let(:ticket) { create_ticket }
    let(:context_manager) do
      Workflow::ContextManagers::WorkflowContextManager.new(
        flow_root: workflow.events.first,
        workflow: workflow,
        evaluate_on: ticket
      )
    end

    it 'should generate comprehensive system changes when actions are present' do
      # Set up actions and changes
      context_manager.add_action_performed({ name: :update_priority, field: 'priority' })
      context_manager.add_action_change('priority', [{ old_value: 'low', new_value: 'high' }])

      # Mock ticket to capture system changes
      system_changes_data = nil
      allow(ticket).to receive(:system_changes=) { |data| system_changes_data = data }

      context_manager.send(:collect_action_changes)

      # Verify the system changes structure
      expect(system_changes_data).to be_present
      expect(system_changes_data[:automation][:type]).to eq(14) # 14 is the ticket module_id
      expect(system_changes_data[:rule][:id]).to eq(workflow.id)
      expect(system_changes_data[:rule][:name]).to eq(workflow.transformed_name)
      expect(system_changes_data[:rule][:properties][:current_event_name]).to eq(workflow.events.first.label)
    end

    it 'should not generate system changes when no actions are performed' do
      system_changes_data = nil
      allow(ticket).to receive(:system_changes=) { |data| system_changes_data = data }

      context_manager.send(:collect_action_changes)
      expect(system_changes_data).to be_nil
    end

    it 'should not generate system changes for unsupported object types' do
      unsupported_object = double('unsupported')
      allow(unsupported_object).to receive(:is_a?).and_return(false)

      unsupported_context = Workflow::ContextManagers::WorkflowContextManager.new(
        flow_root: workflow.events.first,
        workflow: workflow,
        evaluate_on: unsupported_object
      )

      unsupported_context.add_action_performed({ name: :test_action })
      expect(unsupported_object).not_to receive(:system_changes=)
      unsupported_context.send(:collect_action_changes)
    end

    describe 'task-specific system changes' do
      it 'should handle task workflow changes with proper task metadata' do
        change = create_change
        task = create_task({ taskable_type:'Itil::Change', taskable_id: change.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], taskable_display_id: change.display_id })

        allow(task).to receive(:title).and_return('Test Task')
        allow(task).to receive(:human_display_id).and_return('T-123')
        allow(task).to receive(:workflow_owner).and_return(14)

        task_context_manager = Workflow::ContextManagers::WorkflowContextManager.new(
          flow_root: workflow.events.first,
          workflow: workflow,
          evaluate_on: task
        )

        # Add some actions
        action = { name: :update_field, field: 'status', value: 'completed' }
        task_context_manager.add_action_performed(action)
        task_context_manager.add_action_change('status_update', { field: 'status', old_value: 'open', new_value: 'completed' })

        # Mock system changes capture
        task_system_changes = nil
        taskable_system_changes = []
        allow(task).to receive(:system_changes=) { |data| task_system_changes = data }
        allow(task).to receive(:taskable_system_changes).and_return(taskable_system_changes)
        allow(task).to receive(:taskable_system_changes=) { |data| taskable_system_changes = data }

        # Execute collection
        task_context_manager.send(:collect_action_changes)

        # Verify task-specific changes were collected
        expect(task_system_changes).to be_present
        expect(task_system_changes[:rule][:changes]).to be_present

        expect(taskable_system_changes).to be_present
        expect(taskable_system_changes.first[:rule][:changes][:update_task]).to be_present
        expect(taskable_system_changes.first[:rule][:changes][:update_task][:properties][:title]).to eq('Test Task')
        expect(taskable_system_changes.first[:rule][:changes][:update_task][:properties][:display_id]).to eq('T-123')
      end
    end
  end

  # =============================================================================
  # TASK WORKFLOW FUNCTIONALITY TESTS
  # =============================================================================

  describe 'Task Workflow Context Management' do
    let(:workflow) { create_simple_workflow }
    let(:change) { create_change }
    let(:problem) { create_problem }

    describe 'Task workflows with regular actions' do
      it 'should handle task workflow with only task actions and no assoc actions' do
        task = create_task({
          taskable_type: 'Itil::Change',
          taskable_id: change.id,
          status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
          taskable_display_id: change.display_id
        })

        allow(task).to receive(:title).and_return('Test Change Task')
        allow(task).to receive(:human_display_id).and_return('T-456')
        allow(task).to receive(:workflow_owner).and_return(14)

        context_manager = Workflow::ContextManagers::WorkflowContextManager.new(
          flow_root: workflow.events.first,
          workflow: workflow,
          evaluate_on: task
        )

        # Add task actions
        context_manager.add_action_performed({ name: :update_status, field: 'status', value: 'in_progress' })
        context_manager.add_action_change('status_change', { field: 'status', old_value: 'open', new_value: 'in_progress' })

        # Mock system changes capture
        task_system_changes = nil
        taskable_system_changes = []
        allow(task).to receive(:system_changes=) { |data| task_system_changes = data }
        allow(task).to receive(:taskable_system_changes).and_return(taskable_system_changes)
        allow(task).to receive(:taskable_system_changes=) { |data| taskable_system_changes = data }

        # Execute
        context_manager.send(:collect_action_changes)

        expect(task_system_changes).to be_present
        expect(task_system_changes[:rule][:changes]).to be_present

        expect(taskable_system_changes).to be_present
        expect(taskable_system_changes.first[:rule][:changes][:update_task]).to be_present
        expect(taskable_system_changes.first[:rule][:changes][:update_task][:properties][:title]).to eq('Test Change Task')
        expect(taskable_system_changes.first[:rule][:changes][:update_task][:properties][:display_id]).to eq('T-456')
      end

      it 'should handle task workflow with both task and associated actions' do
        task = create_task({
          taskable_type: 'Itil::Problem',
          taskable_id: problem.id,
          status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
          taskable_display_id: problem.display_id
        })

        allow(task).to receive(:title).and_return('Test Problem Task')
        allow(task).to receive(:human_display_id).and_return('T-789')
        allow(task).to receive(:workflow_owner).and_return(14)
        allow(task).to receive(:taskable).and_return(problem)
        allow(problem).to receive(:save).and_return(true)
        allow(problem).to receive(:workflow_owner).and_return(14)

        context_manager = Workflow::ContextManagers::WorkflowContextManager.new(
          flow_root: workflow.events.first,
          workflow: workflow,
          evaluate_on: task
        )

        # Add task actions
        context_manager.add_action_performed({ name: :update_task_status, field: 'status', value: 'completed' })
        context_manager.add_action_change('task_status', { field: 'status', old_value: 'open', new_value: 'completed' })

        # Add associated actions (for the taskable - problem)
        context_manager.assoc_actions_performed = [{ name: :update_problem_priority, field: 'priority', value: 'high' }]
        context_manager.assoc_action_changes = { 'priority' => [{ field: 'priority', old_value: 'medium', new_value: 'high' }] }

        # Mock system changes capture
        task_system_changes = nil
        taskable_system_changes = []
        allow(task).to receive(:system_changes=) { |data| task_system_changes = data }
        allow(task).to receive(:taskable_system_changes).and_return(taskable_system_changes)
        allow(task).to receive(:taskable_system_changes=) { |data| taskable_system_changes = data }

        # Execute
        context_manager.send(:collect_action_changes)

        # Verify both task and associated changes
        expect(task_system_changes).to be_present
        expect(task_system_changes[:rule][:changes]).to be_present

        expect(taskable_system_changes).to be_present

        # Check that associated changes were merged with task changes
        parent_changes = taskable_system_changes.first
        expect(parent_changes[:rule][:changes][:update_task]).to be_present
        expect(parent_changes[:rule][:changes][:update_task][:properties][:title]).to eq('Test Problem Task')
        expect(parent_changes[:rule][:properties]).to be_present
      end

      it 'should handle task workflow with subflow changes' do
        task = create_task({
          taskable_type: 'Itil::Change',
          taskable_id: change.id,
          status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
          taskable_display_id: change.display_id
        })

        allow(task).to receive(:title).and_return('Task with Subflow')
        allow(task).to receive(:human_display_id).and_return('T-SF1')
        allow(task).to receive(:workflow_owner).and_return(14)

        context_manager = Workflow::ContextManagers::WorkflowContextManager.new(
          flow_root: workflow.events.first,
          workflow: workflow,
          evaluate_on: task
        )

        # Add task actions
        context_manager.add_action_performed({ name: :task_action, field: 'status', value: 'completed' })
        context_manager.add_action_change('task_update', { field: 'status', old_value: 'open', new_value: 'completed' })

        # Mock subflow changes on the task
        subflow_changes = {
          'subflow_exec_123' => {
            rule: {
              properties: { subflow_info: { name: 'Test Subflow', id: 999 } },
              changes: { subflow_field: 'subflow_value' }
            }
          }
        }

        task.instance_variable_set(:@has_subflow_changes, true)
        task.instance_variable_set(:@subflow_system_changes, subflow_changes)

        # Mock system changes capture
        task_system_changes = nil
        taskable_system_changes = []
        allow(task).to receive(:system_changes=) { |data| task_system_changes = data }
        allow(task).to receive(:taskable_system_changes).and_return(taskable_system_changes)
        allow(task).to receive(:taskable_system_changes=) { |data| taskable_system_changes = data }

        # Execute
        context_manager.send(:collect_action_changes)

        # Verify subflow changes were merged
        expect(task_system_changes).to be_present
        expect(taskable_system_changes).to be_present
        merged_changes = taskable_system_changes.first
        expect(merged_changes[:rule][:subflow_changes]).to be_present
        expect(merged_changes[:rule][:subflow_changes].first[:execution_id]).to eq('subflow_exec_123')

        # Verify subflow changes were cleared after merging
        expect(task.instance_variable_get(:@has_subflow_changes)).to be_nil
        expect(task.instance_variable_get(:@subflow_system_changes)).to be_nil
      end
    end
  end

  # =============================================================================
  # SUBFLOW CONTEXT MANAGER TESTS
  # =============================================================================

  describe 'Subflow Context Manager' do
    let(:workflow) { create_simple_workflow }
    let(:parent_workflow) { create_simple_workflow }
    let(:change) { create_change }
    let(:execution_job_id) { SecureRandom.uuid }

    before do
      # Mock redis keys and parent workflow event data
      allow(BaseRedis).to receive(:get_key).and_return(
        { event_id: parent_workflow.events.first.id, flow_root_class: parent_workflow.events.first.class.name }.to_json
      )
    end

    describe 'Task workflows in subflow context' do
      it 'should handle subflow task workflow with only task actions and approval as leaf node' do
        task = create_task({
          taskable_type: 'Itil::Change',
          taskable_id: change.id,
          status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
          taskable_display_id: change.display_id
        })

        allow(task).to receive(:title).and_return('Subflow Task')
        allow(task).to receive(:human_display_id).and_return('T-SF2')
        allow(task).to receive(:workflow_owner).and_return(14)
        task.instance_variable_set(:@current_subflow_execution_id, 'subflow_exec_456')
        task.instance_variable_set(:@subflow_node_id, 12345)

        subflow_context_manager = Workflow::ContextManagers::SubflowContextManager.new(
          flow_root: workflow.events.first,
          workflow: workflow,
          evaluate_on: task,
          execution_job_id: execution_job_id
        )

        task.taskable.approval_meta_info = {}
        task.taskable.workflow_approval_info = {}

        # Add task actions
        subflow_context_manager.add_action_performed({ name: :subflow_task_action, field: 'status', value: 'completed' })
        subflow_context_manager.add_action_change('subflow_task_update', { field: 'status', old_value: 'open', new_value: 'completed' })

        # Execute
        subflow_context_manager.send(:collect_action_changes)

        # Verify subflow task changes were embedded
        expect(task.instance_variable_get(:@has_subflow_changes)).to be_truthy
        subflow_changes = task.instance_variable_get(:@subflow_system_changes)
        expect(subflow_changes).to be_present
        expect(subflow_changes['subflow_exec_456']).to be_present
        expect(subflow_changes['subflow_exec_456'][:rule][:meta][:approval_as_leaf]).to be_truthy
        expect(task.taskable.approval_meta_info[:linear_resumption]).to be_truthy
        expect(subflow_changes['subflow_exec_456'][:rule][:properties][:subflow_info]).to be_present
      end

      it 'should handle subflow task workflow with associated actions' do
        task = create_task({
          taskable_type: 'Itil::Change',
          taskable_id: change.id,
          status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
          taskable_display_id: change.display_id
        })

        allow(task).to receive(:title).and_return('Subflow Task with Assoc')
        allow(task).to receive(:human_display_id).and_return('T-SF3')
        allow(task).to receive(:workflow_owner).and_return(14)
        allow(task).to receive(:taskable).and_return(change)
        allow(change).to receive(:workflow_owner).and_return(14)
        task.instance_variable_set(:@current_subflow_execution_id, 'subflow_exec_789')
        task.instance_variable_set(:@subflow_node_id, 12345)

        subflow_context_manager = Workflow::ContextManagers::SubflowContextManager.new(
          flow_root: workflow.events.first,
          workflow: workflow,
          evaluate_on: task,
          execution_job_id: execution_job_id
        )

        # Add task actions
        subflow_context_manager.add_action_performed({ name: :subflow_task_action, field: 'status', value: 'completed' })
        subflow_context_manager.add_action_change('subflow_task_update', { field: 'status', old_value: 'open', new_value: 'completed' })

        # Add associated actions
        subflow_context_manager.assoc_actions_performed = [{ name: :subflow_assoc_action, field: 'priority', value: 'high' }]
        subflow_context_manager.assoc_action_changes = { 'priority' => [{ field: 'priority', old_value: 'medium', new_value: 'high' }] }

        # Execute (covers lines 58-84 in subflow_context_manager.rb)
        subflow_context_manager.send(:collect_action_changes)

        # Verify subflow changes with associated actions were embedded
        expect(task.instance_variable_get(:@has_subflow_changes)).to be_truthy
        subflow_changes = task.instance_variable_get(:@subflow_system_changes)
        expect(subflow_changes).to be_present
        expect(subflow_changes['subflow_exec_789']).to be_present

        # Verify the changes include both task and associated action data
        embedded_changes = subflow_changes['subflow_exec_789']
        expect(embedded_changes[:rule][:properties][:subflow_info]).to be_present
        expect(embedded_changes[:rule][:changes]).to be_present
      end

      it 'should handle subflow with invisible event response' do
        task = create_task({
          taskable_type: 'Itil::Change',
          taskable_id: change.id,
          status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
          taskable_display_id: change.display_id
        })

        allow(task).to receive(:workflow_owner).and_return(14)
        task.instance_variable_set(:@current_subflow_execution_id, 'subflow_exec_invisible')
        task.instance_variable_set(:@subflow_node_id, 12345)

        # Create invisible flow root
        invisible_event = workflow.events.first
        allow(invisible_event).to receive(:invisible?).and_return(true)
        allow(invisible_event).to receive(:label).and_return('Invisible Event Response')

        subflow_context_manager = Workflow::ContextManagers::SubflowContextManager.new(
          flow_root: invisible_event,
          workflow: workflow,
          evaluate_on: task,
          execution_job_id: execution_job_id
        )

        # Add actions
        subflow_context_manager.add_action_performed({ name: :invisible_action, field: 'status', value: 'completed' })
        subflow_context_manager.add_action_change('invisible_update', { field: 'status', old_value: 'open', new_value: 'completed' })

        # Execute
        subflow_context_manager.send(:collect_action_changes)

        # Verify hidden event response was captured
        subflow_changes = task.instance_variable_get(:@subflow_system_changes)
        expect(subflow_changes).to be_present
        embedded_changes = subflow_changes['subflow_exec_invisible']
        expect(embedded_changes[:hidden_event_response]).to eq('Invisible Event Response')
      end

      it 'should handle subflow task with non-trackable taskable in associated actions' do
        # Create a task with a valid taskable but make track_changes? return false
        task = create_task({
          taskable_type: 'Itil::Change',
          taskable_id: change.id,
          status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
          taskable_display_id: change.display_id
        })

        # Mock the taskable to not be trackable
        allow(change).to receive(:is_a?).and_return(false) # Not a supported type for track_changes?
        allow(change).to receive(:workflow_owner).and_return(14)

        allow(task).to receive(:title).and_return('Task with Unsupported Taskable')
        allow(task).to receive(:human_display_id).and_return('T-UNSUPP')
        allow(task).to receive(:workflow_owner).and_return(14)
        allow(task).to receive(:taskable).and_return(change)
        task.instance_variable_set(:@current_subflow_execution_id, 'subflow_exec_unsupp')
        task.instance_variable_set(:@subflow_node_id, 12345)

        subflow_context_manager = Workflow::ContextManagers::SubflowContextManager.new(
          flow_root: workflow.events.first,
          workflow: workflow,
          evaluate_on: task,
          execution_job_id: execution_job_id
        )

        # Add task actions
        subflow_context_manager.add_action_performed({ name: :task_action, field: 'status', value: 'completed' })
        subflow_context_manager.add_action_change('task_update', { field: 'status', old_value: 'open', new_value: 'completed' })

        # Add associated actions - but taskable is not trackable
        subflow_context_manager.assoc_actions_performed = [{ name: :unsupported_action, field: 'some_field', value: 'some_value' }]
        subflow_context_manager.assoc_action_changes = { 'some_field' => [{ field: 'some_field', old_value: 'old', new_value: 'new' }] }

        # Execute
        subflow_context_manager.send(:collect_action_changes)

        # Verify only task changes were embedded (no associated changes due to unsupported taskable)
        expect(task.instance_variable_get(:@has_subflow_changes)).to be_truthy
        subflow_changes = task.instance_variable_get(:@subflow_system_changes)
        expect(subflow_changes).to be_present
        expect(subflow_changes['subflow_exec_unsupp']).to be_present

        # The changes should only contain task-level data since taskable is not trackable
        embedded_changes = subflow_changes['subflow_exec_unsupp']
        expect(embedded_changes[:rule][:properties][:subflow_info]).to be_present
        expect(embedded_changes[:rule][:changes]).to be_present
      end
    end
  end

  # =============================================================================
  # WORKFLOW EVENT CONTEXT MANAGEMENT
  # =============================================================================

  describe 'Workflow Event Context Management' do
    let(:workflow) { create_simple_workflow }
    let(:ticket) { create_ticket }

    describe 'wf_event_id clearing during workflow resume' do
      it 'should clear wf_event_id when flow_root id matches evaluate_on wf_event_id for non-approval events' do
        context_manager = Workflow::ContextManagers::WorkflowContextManager.new(
          flow_root: workflow.events.first,
          workflow: workflow,
          evaluate_on: ticket
        )

        # Set up scenario where ticket has wf_event_id matching the flow_root
        ticket.wf_event_id = workflow.events.first.id

        # Mock the approval check to return false (non-approval event)
        allow(workflow.events.first).to receive(:respond_to?).with(:approval_event?).and_return(true)
        allow(workflow.events.first).to receive(:approval_event?).and_return(false)

        original_wf_event_id = ticket.wf_event_id
        expect(original_wf_event_id).to be_present

        # Execute before_call which should clear wf_event_id
        context_manager.before_call

        # Verify wf_event_id was cleared
        expect(ticket.wf_event_id).to be_nil
      end

      it 'should not clear wf_event_id when ids do not match' do
        context_manager = Workflow::ContextManagers::WorkflowContextManager.new(
          flow_root: workflow.events.first,
          workflow: workflow,
          evaluate_on: ticket
        )

        # Set wf_event_id to different value
        ticket.wf_event_id = workflow.events.first.id + 999
        original_wf_event_id = ticket.wf_event_id

        context_manager.before_call

        # Verify wf_event_id was not cleared
        expect(ticket.wf_event_id).to eq(original_wf_event_id)
      end
    end

    describe 'next event context handling' do
      it 'should handle invisible event context properly' do
        context_manager = Workflow::ContextManagers::WorkflowContextManager.new(
          flow_root: workflow.events.first,
          workflow: workflow,
          evaluate_on: ticket
        )

        # Create an invisible next event
        invisible_event = double('invisible_event')
        allow(invisible_event).to receive(:invisible?).and_return(true)
        context_manager.instance_variable_set(:@next_event, invisible_event)

        # Mock context variable name
        allow(context_manager).to receive(:context_variable_name).and_return(:@workflow_context)

        # Mock the helper methods
        expect(context_manager).to receive(:handle_invisible_event_context)
        context_manager.send(:handle_next_event_context)

        # Verify context variable was cleared
        expect(ticket.instance_variable_get(:@workflow_context)).to eq({})
      end

      it 'should handle default context clearing for normal completion' do
        context_manager = Workflow::ContextManagers::WorkflowContextManager.new(
          flow_root: workflow.events.first,
          workflow: workflow,
          evaluate_on: ticket
        )

        # No next event (normal completion)
        context_manager.instance_variable_set(:@next_event, nil)

        allow(context_manager).to receive(:context_variable_name).and_return(:@workflow_context)
        expect(context_manager).to receive(:handle_default_context)

        context_manager.send(:handle_next_event_context)
      end

      it 'should handle_invisible_event_context' do
        context_manager = Workflow::ContextManagers::WorkflowContextManager.new(
          flow_root: workflow.events.first,
          workflow: workflow,
          evaluate_on: ticket
        )

        ticket.wf_event_id = workflow.events.first.id
        allow(context_manager).to receive(:should_store_approval_job?).and_return(true)
        allow(context_manager).to receive(:should_clear_failed_action?).and_return(true)
        allow(context_manager).to receive(:store_context_data).and_return(true)

        context_manager.send(:handle_invisible_event_context)

        expect(ticket.wf_event_id).to be_nil
        expect(context_manager.send(:store_parent_workflow_context)).to be_nil
      end
    end
  end

  # =============================================================================
  # APPROVAL WORKFLOW BUSINESS LOGIC
  # =============================================================================

  describe 'Approval Workflow Handling' do
    let(:workflow) { create_approval_workflow }
    let(:ticket) { create_ticket }
    let(:test_wf_jid) { SecureRandom.uuid }

    before do
      allow(Current).to receive(:wf_jid).and_return(test_wf_jid)
    end

    describe 'approval job ID management' do
      let(:context_manager) do
        Workflow::ContextManagers::WorkflowContextManager.new(
          flow_root: workflow.events.first,
          workflow: workflow,
          evaluate_on: ticket
        )
      end

      it 'should store approval job ID when conditions are met' do
        # Set up approval scenario
        event = workflow.events.find_by(wf_node: 2)
        ticket.wf_event_id = event.id
        allow(ticket).to receive(:workflow_event).and_return(event)
        allow(event).to receive(:approval_event?).and_return(true)

        expect(BaseRedis).to receive(:add_to_hash).with(
          "WF_APPROVAL_JOB_IDS:#{@account.id}",
          "#{ticket.display_id}_#{ticket.wf_event_id}",
          test_wf_jid
        )

        context_manager.send(:store_job_id_for_approval, ticket)
      end

      it 'should clear approval job ID when needed' do
        expect(BaseRedis).to receive(:hdel).with(
          "WF_APPROVAL_JOB_IDS:#{@account.id}",
          "#{ticket.display_id}_#{workflow.events.first.id}"
        )

        context_manager.send(:clear_job_id_for_approval, ticket)
      end

      it 'should determine when to store approval job based on workflow state' do
        # Set up ticket with wf_event_id to match approval scenario
        event = workflow.events.find_by(wf_node: 2)
        ticket.wf_event_id = event.id
        context_manager.instance_variable_set(:@next_event, event)
        allow(ticket).to receive(:workflow_event).and_return(event)

        # Case 1: Should store when parallel approvals are disabled (regardless of er_nonblocking_approvals)
        Account.current.clear_parallel_approvals!
        expect(context_manager.send(:should_store_approval_job?)).to be_truthy

        # Case 2: Should store when parallel approvals are enabled but nonblocking approvals are disabled
        Account.current.enable_parallel_approvals!
        Account.current.clear_er_nonblocking_approvals!
        expect(context_manager.send(:should_store_approval_job?)).to be_truthy

        # Case 3: Should not store when both parallel approvals and nonblocking approvals are enabled
        Account.current.enable_parallel_approvals!
        Account.current.enable_er_nonblocking_approvals!
        expect(context_manager.send(:should_store_approval_job?)).to be_falsey

        # Restore state for other tests
        Account.current.enable_parallel_approvals!
        Account.current.clear_er_nonblocking_approvals!
      end

      it 'should not store approval job when workflow event is not an approval event' do
        # Set up ticket with non-approval event
        non_approval_event = workflow.events.find_by(wf_node: 1)
        approval_event = workflow.events.find_by(wf_node: 2)
        ticket.wf_event_id = approval_event.id
        context_manager.instance_variable_set(:@next_event, non_approval_event)
        allow(ticket).to receive(:workflow_event).and_return(non_approval_event)
        allow(non_approval_event).to receive(:approval_event?).and_return(false)

        # Case 4: Should not store when not an approval event (regardless of flag states)
        Account.current.clear_parallel_approvals!
        expect(context_manager.send(:should_store_approval_job?)).to be_falsey

        Account.current.enable_parallel_approvals!
        Account.current.clear_er_nonblocking_approvals!
        expect(context_manager.send(:should_store_approval_job?)).to be_falsey

        Account.current.enable_parallel_approvals!
        Account.current.enable_er_nonblocking_approvals!
        expect(context_manager.send(:should_store_approval_job?)).to be_falsey

        # Restore state for other tests
        Account.current.enable_parallel_approvals!
        Account.current.clear_er_nonblocking_approvals!
      end
    end
  end

  # =============================================================================
  # SUBFLOW CHANGES MERGING
  # =============================================================================

  describe 'Subflow Changes Merging' do
    let(:workflow) { create_simple_workflow }
    let(:ticket) { create_ticket }
    let(:context_manager) do
      Workflow::ContextManagers::WorkflowContextManager.new(
        flow_root: workflow.events.first,
        workflow: workflow,
        evaluate_on: ticket
      )
    end

    it 'should properly merge multiple subflow execution changes into parent changes' do
      parent_changes = {
        automation: { type: 'ticket' },
        rule: {
          id: workflow.id,
          name: workflow.transformed_name,
          workspace_id: workflow.workspace_id,
          properties: { current_event_name: workflow.events.first.label },
          changes: { priority: 'high', status: 'pending' }
        }
      }

      subflow_changes_collection = {
        'exec_001' => {
          rule: {
            properties: {
              subflow_info: { name: 'Subflow A', id: 101 },
              waiting_event_names: ['Approval Required']
            },
            changes: { approved: true, approver: 'manager@example.com' }
          },
          hidden_event_response: { success: true, timestamp: Time.current }
        },
        'exec_002' => {
          rule: {
            properties: {
              subflow_info: { name: 'Subflow B', id: 102 },
              waiting_event_names: ['Notification Sent']
            },
            changes: { notification_sent: true, recipients: ['user@example.com'] }
          },
          hidden_event_response: { success: true, timestamp: Time.current }
        }
      }

      merged = context_manager.send(:merge_subflow_changes, parent_changes, subflow_changes_collection)

      # Verify parent changes are preserved
      expect(merged[:automation]).to eq(parent_changes[:automation])
      expect(merged[:rule][:id]).to eq(parent_changes[:rule][:id])
      expect(merged[:rule][:changes]).to eq(parent_changes[:rule][:changes])

      # Verify subflow changes are properly nested
      expect(merged[:rule][:subflow_changes]).to be_present
      expect(merged[:rule][:subflow_changes].length).to eq(2)

      # Verify each subflow execution is properly structured
      exec001 = merged[:rule][:subflow_changes].find { |sf| sf[:execution_id] == 'exec_001' }
      expect(exec001[:subflow_info]).to eq({ name: 'Subflow A', id: 101 })
      expect(exec001[:changes]).to eq({ approved: true, approver: 'manager@example.com' })
      expect(exec001[:waiting_event_names]).to eq(['Approval Required'])

      exec002 = merged[:rule][:subflow_changes].find { |sf| sf[:execution_id] == 'exec_002' }
      expect(exec002[:subflow_info]).to eq({ name: 'Subflow B', id: 102 })
      expect(exec002[:changes]).to eq({ notification_sent: true, recipients: ['user@example.com'] })
    end

    it 'should return parent changes unchanged when no subflow changes exist' do
      parent_changes = {
        automation: { type: 'ticket' },
        rule: { id: workflow.id, changes: { priority: 'high' } }
      }

      merged = context_manager.send(:merge_subflow_changes, parent_changes, nil)
      expect(merged).to eq(parent_changes)

      merged_empty = context_manager.send(:merge_subflow_changes, parent_changes, {})
      expect(merged_empty[:rule][:subflow_changes]).to eq([])
    end

    it 'should handle subflow changes with missing rule or changes data' do
      parent_changes = {
        automation: { type: 'ticket' },
        rule: { id: workflow.id, changes: { priority: 'high' } }
      }

      # Test with subflow that has no rule section (covers line 245)
      subflow_changes_no_rule = {
        'exec_no_rule' => {
          automation: { type: 'subflow' }
          # Missing :rule section
        }
      }

      merged = context_manager.send(:merge_subflow_changes, parent_changes, subflow_changes_no_rule)
      expect(merged[:rule][:subflow_changes]).to eq([])

      # Test with subflow that has rule but no changes (covers line 245)
      subflow_changes_no_changes = {
        'exec_no_changes' => {
          rule: {
            properties: { subflow_info: { name: 'Test', id: 123 } }
            # Missing :changes section
          }
        }
      }

      merged2 = context_manager.send(:merge_subflow_changes, parent_changes, subflow_changes_no_changes)
      expect(merged2[:rule][:subflow_changes]).to eq([])
    end
  end

  describe 'Misc cases' do
    let(:workflow) { create_simple_workflow }
    let(:parent_workflow) { create_simple_workflow }
    let(:execution_job_id) { SecureRandom.uuid }
    let(:ticket) { create_ticket }

    it 'should handle redis cases' do
      allow_any_instance_of(Workflow::ContextManagers::SubflowContextManager).to receive(:get_parent_workflow_event).and_return(parent_workflow.events.first)
      context_manager = Workflow::ContextManagers::SubflowContextManager.new(
                          flow_root: workflow.events.first,
                          workflow: workflow,
                          evaluate_on: ticket,
                          execution_job_id: execution_job_id
                        )
      allow_any_instance_of(Account).to receive(:wf_seamless_exe?).and_return(false)
      context_manager.send(:handle_default_context)
      expect(context_manager.send(:handle_default_context)).to be_nil
      allow_any_instance_of(Account).to receive(:wf_seamless_exe?).and_call_original

      allow(Current).to receive(:wf_jid).and_return(nil)
      expect(context_manager.send(:store_job_id_for_approval, ticket)).to be_nil

      jid = SecureRandom.uuid
      allow(Current).to receive(:wf_jid).and_return(jid)
      ticket.wf_event_id = workflow.events.first.id
      ticket.instance_variable_set(:@subflow_node_id, 12345)
      context_manager.send(:store_job_id_for_approval, ticket)
      result = "#{jid}#{Workflow::Constants::APPROVAL_JOB_ID_DELIMITER}12345"
      approval_job_id = BaseRedis.get_value_from_hash_key(Itil::RedisKeys::WF_APPROVAL_JOB_IDS % { account_id: Account.current.id }, "#{ticket.display_id}_#{ticket.wf_event_id}")
      expect(approval_job_id).to eq(result)
    ensure
      BaseRedis.remove_key(Itil::RedisKeys::WF_APPROVAL_JOB_IDS % { account_id: Account.current.id })
    end

    it 'should return when not actions performed' do
      allow_any_instance_of(Workflow::ContextManagers::SubflowContextManager).to receive(:get_parent_workflow_event).and_return(parent_workflow.events.first)
      context_manager = Workflow::ContextManagers::SubflowContextManager.new(
        flow_root: workflow.events.first,
        workflow: workflow,
        evaluate_on: ticket,
        execution_job_id: execution_job_id
      )
      context_manager.instance_variable_set(:@actions_performed, [])
      expect(context_manager.send(:collect_task_changes, ticket)).to be_nil

      change = create_change
      task = create_task({
        taskable_type: 'Itil::Change',
        taskable_id: change.id,
        status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
        taskable_display_id: change.display_id
      })
      context_manager = Workflow::ContextManagers::SubflowContextManager.new(
        flow_root: workflow.events.first,
        workflow: workflow,
        evaluate_on: task,
        execution_job_id: execution_job_id
      )
      allow(context_manager).to receive(:track_changes?).and_return(true)
      allow(context_manager).to receive(:collect_action_changes_data).and_return(true)
      allow(context_manager).to receive(:embed_changes).and_return(true)
      expect(context_manager.send(:collect_assoc_action_changes, task, nil)).to be_truthy
    end

    it 'should save taskables when associated actions performed in subflow' do
      change = create_change
      task = create_task({
        taskable_type: 'Itil::Change',
        taskable_id: change.id,
        status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
        taskable_display_id: change.display_id
      })

      context_manager = Workflow::ContextManagers::WorkflowContextManager.new(
        flow_root: workflow.events.first,
        workflow: workflow,
        evaluate_on: task
      )

      context_manager.add_action_performed({ name: :subflow_task_action, field: 'status', value: 'completed' })
      context_manager.add_action_change('subflow_task_update', { field: 'status', old_value: 'open', new_value: 'completed' })

      allow(context_manager).to receive(:subflow_assoc_actions_performed).and_return(true)
      expect(task.taskable.priority).to eq(1)
      task.taskable.priority = 2
      context_manager.send(:collect_action_changes)
      expect(task.taskable.priority).to eq(2)
    end

    it 'should handle when subflow assoc actions performed and approval as leaf node' do
      allow_any_instance_of(Workflow::ContextManagers::SubflowContextManager).to receive(:get_parent_workflow_event).and_return(workflow.events.first)
      subflow_context_manager = Workflow::ContextManagers::SubflowContextManager.new(
        flow_root: workflow.events.first,
        workflow: workflow,
        evaluate_on: ticket,
        execution_job_id: execution_job_id
      )
      ticket.instance_variable_set(:@current_subflow_execution_id, 'subflow_exec_789')
      subflow_context_manager.add_action_performed({ name: :subflow_task_action, field: 'status', value: 'completed' })
      subflow_context_manager.add_action_change('subflow_task_update', { field: 'status', old_value: 'open', new_value: 'completed' })

      # approval as leaf node
      ticket.approval_meta_info = {}
      ticket.workflow_approval_info = {}

      subflow_context_manager.send(:collect_action_changes)
      changes = ticket.instance_variable_get(:@subflow_system_changes)
      expect(changes['subflow_exec_789'][:rule][:meta][:approval_as_leaf]).to be_truthy
      expect(ticket.approval_meta_info[:linear_resumption]).to be_truthy
      changes[:subflow_assoc_actions] = true
      ticket.instance_variable_set(:@subflow_system_changes, changes)

      workflow_context_manager = Workflow::ContextManagers::WorkflowContextManager.new(
        flow_root: workflow.events.first,
        workflow: workflow,
        evaluate_on: ticket
      )

      workflow_context_manager.add_action_performed({ name: :subflow_task_action, field: 'status', value: 'completed' })
      workflow_context_manager.add_action_change('subflow_task_update', { field: 'status', old_value: 'open', new_value: 'completed' })

      workflow_context_manager.send(:collect_action_changes)
      changes = ticket.instance_variable_get(:@central_changes)
      expect(changes[:system_changes]).to be_present
      expect(changes[:system_changes].first[:subflow_changes].first.key?(:subflow_assoc_actions)).to be_falsey
    end
  end

  # =============================================================================
  # FAILED ACTION TRACKING AND EDGE CASES
  # =============================================================================

  describe 'Failed Action Tracking and Edge Cases' do
    let(:workflow) { create_simple_workflow }
    let(:ticket) { create_ticket }
    let(:context_manager) do
      Workflow::ContextManagers::WorkflowContextManager.new(
        flow_root: workflow.events.first,
        workflow: workflow,
        evaluate_on: ticket
      )
    end

    describe '#failed_actions_performed' do
      it 'should add failed actions to actions_performed array' do
        failed_action = { name: :failed_update, reason: 'validation_error', field: 'status' }

        expect(context_manager.actions_performed).to be_empty
        context_manager.failed_actions_performed(failed_action)

        expect(context_manager.actions_performed).to include(failed_action)
        expect(context_manager.actions_performed.length).to eq(1)
      end

      it 'should handle multiple failed actions sequentially' do
        failed_action1 = { name: :failed_update, field: 'priority', reason: 'invalid_value' }
        failed_action2 = { name: :failed_notification, recipient: 'invalid@email', reason: 'email_error' }

        context_manager.failed_actions_performed(failed_action1)
        context_manager.failed_actions_performed(failed_action2)

        expect(context_manager.actions_performed).to include(failed_action1, failed_action2)
        expect(context_manager.actions_performed.length).to eq(2)
      end
    end

    describe 'private method coverage for edge cases' do
      it 'should test initialize_action_tracking private method' do
        # Force the method to be called by accessing it
        context_manager.send(:initialize_action_tracking)

        expect(context_manager.action_changes).to eq({})
        expect(context_manager.actions_performed).to eq([])
      end

      it 'should test store_parent_workflow_context method' do
        context_manager.instance_variable_set(:@hidden_node_encountered, true)

        expect(context_manager).to receive(:store_context_data).with(ticket, workflow.id)

        # Mock the method and verify the instance variable is removed
        context_manager.send(:store_parent_workflow_context)

        expect(context_manager.instance_variable_defined?(:@hidden_node_encountered)).to be_falsey
      end

      it 'should test clear_context_if_needed when approval_event and not parallel_approvals' do
        # Mock approval_event? to return true
        allow(context_manager).to receive(:approval_event?).and_return(true)

        # Case 1: Should clear when parallel approvals are disabled
        Account.current.clear_parallel_approvals!
        expect(context_manager).to receive(:clear_job_id_for_approval).with(ticket)
        context_manager.send(:clear_context_if_needed)

        # Case 2: Should clear when parallel approvals enabled but nonblocking approvals disabled
        Account.current.enable_parallel_approvals!
        Account.current.clear_er_nonblocking_approvals!
        expect(context_manager).to receive(:clear_job_id_for_approval).with(ticket)
        context_manager.send(:clear_context_if_needed)

        # Restore state for other tests
        Account.current.enable_parallel_approvals!
        Account.current.clear_er_nonblocking_approvals!
      end

      it 'should not clear context when both parallel approvals and nonblocking approvals are enabled' do
        # Mock approval_event? to return true
        allow(context_manager).to receive(:approval_event?).and_return(true)

        # Case 3: Should not clear when both parallel approvals and nonblocking approvals are enabled
        Account.current.enable_parallel_approvals!
        Account.current.enable_er_nonblocking_approvals!
        expect(context_manager).not_to receive(:clear_job_id_for_approval)
        context_manager.send(:clear_context_if_needed)

        # Restore state for other tests
        Account.current.enable_parallel_approvals!
        Account.current.clear_er_nonblocking_approvals!
      end

      it 'should not clear context when not an approval event' do
        # Case 4: Should not clear when not an approval event (regardless of flag states)
        allow(context_manager).to receive(:approval_event?).and_return(false)

        Account.current.clear_parallel_approvals!
        expect(context_manager).not_to receive(:clear_job_id_for_approval)
        context_manager.send(:clear_context_if_needed)

        Account.current.enable_parallel_approvals!
        Account.current.clear_er_nonblocking_approvals!
        expect(context_manager).not_to receive(:clear_job_id_for_approval)
        context_manager.send(:clear_context_if_needed)

        Account.current.enable_parallel_approvals!
        Account.current.enable_er_nonblocking_approvals!
        expect(context_manager).not_to receive(:clear_job_id_for_approval)
        context_manager.send(:clear_context_if_needed)

        # Restore state for other tests
        Account.current.enable_parallel_approvals!
        Account.current.clear_er_nonblocking_approvals!
      end

      it 'should test subflow_assoc_actions_performed when evaluate_on has subflow changes' do
        ticket.instance_variable_set(:@has_subflow_changes, true)
        ticket.instance_variable_set(:@subflow_system_changes, { subflow_assoc_actions: true })

        result = context_manager.send(:subflow_assoc_actions_performed)
        expect(result).to be_truthy
      end

      it 'should test store_job_id_for_approval with Current.wf_jid present' do
        test_jid = SecureRandom.uuid
        allow(Current).to receive(:wf_jid).and_return(test_jid)
        ticket.wf_event_id = workflow.events.first.id

        expect(BaseRedis).to receive(:add_to_hash).with(
          "WF_APPROVAL_JOB_IDS:#{@account.id}",
          "#{ticket.display_id}_#{ticket.wf_event_id}",
          test_jid
        )

        context_manager.send(:store_job_id_for_approval, ticket)
      end

      it 'should test merge_subflow_changes edge case with missing rule or changes' do
        parent_changes = {
          automation: { type: 'ticket' },
          rule: { id: workflow.id, changes: { priority: 'high' } }
        }

        # Test with subflow_changes that has no rule section
        subflow_changes_no_rule = {
          'exec_001' => {
            automation: { type: 'subflow' }
            # Missing :rule section
          }
        }

        merged = context_manager.send(:merge_subflow_changes, parent_changes, subflow_changes_no_rule)
        expect(merged[:rule][:subflow_changes]).to eq([])

        # Test with subflow_changes that has rule but no changes
        subflow_changes_no_changes = {
          'exec_002' => {
            rule: {
              properties: { subflow_info: { name: 'Test', id: 123 } }
              # Missing :changes section
            }
          }
        }

        merged2 = context_manager.send(:merge_subflow_changes, parent_changes, subflow_changes_no_changes)
        expect(merged2[:rule][:subflow_changes]).to eq([])
      end
    end
  end

  # =============================================================================
  # COMPLETE WORKFLOW LIFECYCLE INTEGRATION
  # =============================================================================

  describe 'Complete Workflow Context Lifecycle' do
    let(:workflow) { create_complex_workflow }
    let(:ticket) { create_ticket }
    let(:test_wf_jid) { SecureRandom.uuid }

    before do
      allow(Current).to receive(:wf_jid).and_return(test_wf_jid)
    end

    it 'should handle end-to-end workflow context lifecycle with real business logic' do
      context_manager = Workflow::ContextManagers::WorkflowContextManager.new(
        flow_root: workflow.events.first,
        workflow: workflow,
        evaluate_on: ticket
      )

      # Mock system_changes to capture the final result
      system_changes_data = nil
      allow(ticket).to receive(:system_changes=) { |data| system_changes_data = data }

      # Phase 1: Initialize and setup context
      context_manager.before_call

      # Phase 2: Simulate comprehensive workflow execution with multiple actions
      context_manager.add_action_performed({
        name: :update_priority,
        field: 'priority',
        from: 'low',
        to: 'high',
        timestamp: Time.current
      })

      context_manager.add_action_performed({
        name: :add_note,
        content: 'Priority escalated via automated workflow',
        author: 'system'
      })

      context_manager.add_action_performed({
        name: :send_notification,
        recipient: 'manager@example.com',
        subject: 'Ticket escalated'
      })

      # Add corresponding changes
      context_manager.add_action_change('priority_escalation', {
        field: 'priority',
        old_value: 'low',
        new_value: 'high',
        reason: 'automatic_escalation'
      })

      context_manager.add_action_change('communication', [
        { type: 'note', content: 'Priority escalated via automated workflow' },
        { type: 'notification', recipient: 'manager@example.com' }
      ])

      # Phase 3: Complete the workflow context processing
      context_manager.after_call

      # Verify the complete system changes structure
      expect(system_changes_data).to be_present
      expect(system_changes_data[:automation][:type]).to eq(14) # 14 is the ticket module_id
      expect(system_changes_data[:rule][:id]).to eq(workflow.id)
      expect(system_changes_data[:rule][:name]).to eq(workflow.transformed_name)
      expect(system_changes_data[:rule][:properties][:current_event_name]).to eq(workflow.events.first.label)
      expect(system_changes_data[:rule][:changes]).to be_present

      # Verify all actions were tracked
      expect(context_manager.actions_performed.length).to eq(3)
      expect(context_manager.action_changes.keys).to include('priority_escalation', 'communication')

      # Verify action details
      priority_action = context_manager.actions_performed.find { |a| a[:name] == :update_priority }
      expect(priority_action[:from]).to eq('low')
      expect(priority_action[:to]).to eq('high')

      note_action = context_manager.actions_performed.find { |a| a[:name] == :add_note }
      expect(note_action[:content]).to include('Priority escalated')
    end
  end

  # =============================================================================
  # HELPER METHODS FOR TEST WORKFLOWS
  # =============================================================================

  private

  def create_simple_workflow
    workflow_config = {
      additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
      events: [{
        wf_node: 1,
        data: { events: [{ name: 'ticket_action', value: 'create' }] },
        flow: { 1 => 40001 },
        label: 'Simple Test Event',
        nodes: [
          simple_action_hash(40001, 'priority', TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high], 'Update Priority')
        ]
      }]
    }
    create_test_workflow(workflow_config)
  end

  def create_approval_workflow
    workflow_config = {
      additional_config: {
        1 => { c: '1', r: '1' },
        2 => { c: '2', r: '1', type: 2 }, # Approval event
        40001 => { c: '3', r: '1' }
      },
      events: [
        {
          wf_node: 1,
          data: { events: [{ name: 'ticket_action', value: 'create' }] },
          flow: { 1 => 2 },
          label: 'Trigger Event',
          nodes: []
        },
        {
          wf_node: 2,
          data: { events: [] },
          flow: { 2 => 40001 },
          additional_config: { visible: 0, type: 1 },
          label: 'Approval Event',
          nodes: [
            simple_action_hash(40001, 'status', ::Ticket::TicketField::TicketStatus::RESOLVED, 'Approve')
          ]
        }
      ]
    }
    create_test_workflow(workflow_config)
  end

  def create_complex_workflow
    workflow_config = {
      additional_config: {
        1 => { c: '1', r: '1' },
        40001 => { c: '2', r: '1' },
        40002 => { c: '3', r: '1' },
        20001 => { c: '4', r: '1' }
      },
      events: [{
        wf_node: 1,
        data: { events: [{ name: 'ticket_action', value: 'create' }] },
        flow: { 1 => 40001, 40001 => 20001, 20001 => { 1 => 40002 } },
        label: 'Complex Workflow Event',
        nodes: [
          simple_action_hash(40001, 'priority', TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high], 'Set Priority'),
          condition_hash(20001, 'status', 'is', ::Ticket::TicketField::TicketStatus::OPEN, 'Check Status'),
          simple_action_hash(40002, 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:high], 'Set Urgency')
        ]
      }]
    }
    create_test_workflow(workflow_config)
  end
end

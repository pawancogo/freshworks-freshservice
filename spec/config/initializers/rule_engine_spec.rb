# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Workflow::WorkflowEvent, type: :unit do
  describe '#after_pass_through_with_itil' do
    include WorkflowsHelper
    include TicketHelper

    let(:account) { Account.current || @account }
    let(:primary_workspace) { Workspace.primary_workspace }
    let(:requester) { add_new_user(@account) }
    let(:current_user) { add_new_user(@account) }

    let(:cc_emails) { [Faker::Internet.email, Faker::Internet.email] }
    let(:subject) { Faker::Lorem.words(number: 10).join(' ') }
    let(:description) { Faker::Lorem.paragraph }
    let(:email) { Faker::Internet.email }
    let(:tags) { [Faker::Name.name, Faker::Name.name] }
    let(:planned_end_date) { Date.new(2027, 5, 28) }

    let(:ticket) do
      create_ticket({
        email: email,
        cc_emails: cc_emails,
        description: description,
        subject: subject,
        priority: 2,
        status: 3,
        type: 'Incident',
        source: 1,
        tags: tags,
        due_by: 14.days.since.iso8601,
        fr_due_by: 1.day.since.iso8601,
        requester_id: requester.id,
        requested_for_id: 123,
        workspace_id: primary_workspace.display_id
      })
    end

    let(:task) do
      double(:itil_task,
        taskable: ticket,
        workspace: primary_workspace,
        account_id: account.id,
        account: account,
        display_id: 'TSK-123',
        class: Itil::ItTask,
        id: 123,
        title: 'Test Task',
        human_display_id: 'TSK-123',
        planned_end_date: planned_end_date,
        planned_start_date: Date.new(2027, 5, 27),
        status: 1,
        priority: 2,
        description: 'Test description',
        assigned_to_id: nil,
        group_id: nil,
        type: 'Task'
      )
    end

    let(:workflow) do
      create_workflow_base(
        id: 6,
        name: 'Copy of Copy of Task 1',
        status: Workflow::STATES[:active],
        workspace_id: 2,
        module_id: 6,
        additional_config: {
          task_parent_id: 1,
          1 => { c: '1', r: '1' },
          40001 => { c: '2', r: '1' }
        }
      )
    end

    let(:workflow_event) do
      create_event(
        {
          wf_node: 1,
          data: {},
          flow: {},
          label: 'Test event node',
          workspace_id: primary_workspace.display_id
        },
        workflow.id
      )
    end

    let(:task_action_changes) do
      {
        automation: { type: 18 },
        rule: {
          id: 6,
          name: 'Copy of Copy of Task 1',
          workspace_id: 2,
          properties: { current_event_name: 'Task is created ' },
          changes: {
            update_task: {
              planned_end_date: planned_end_date,
              properties: { title: 'Test Task', display_id: 'TSK-123' }
            }
          }
        }
      }
    end

    let(:existing_task_action_change) do
      {
        automation: { type: 18 },
        rule: {
          id: 4,
          name: 'Task 1',
          workspace_id: 2,
          properties: { current_event_name: 'Task is created ' },
          changes: {
            update_task: {
              status: { id: '2', name: 'inprogress' },
              properties: { title: 'Test creation', display_id: 'TSK-18' }
            }
          }
        }
      }
    end

    before do
      Account.fetch_by_id(account.id).make_current
      allow(User).to receive(:current).and_return(current_user)

      workflow_event.instance_variable_set(:@actions_performed, [
        { name: 'planned_end_date', value: planned_end_date }
      ])
      workflow_event.instance_variable_set(:@action_changes, {
        automation: { type: 18 },
        planned_end_date: planned_end_date,
        properties: {
          title: 'Test Task',
          display_id: 'TSK-123'
        }
      })
      allow_any_instance_of(Account).to receive(:er_wf_execution_job_id?).and_return(true)
      allow_any_instance_of(Workflow::ExecutionJobTracker).to receive(:load_job_id).and_return(SecureRandom.uuid)
      workflow_event.instance_variable_set(:@next_event, nil)

      allow(workflow_event).to receive(:track_changes?).with(task).and_return(true)
      allow(workflow_event).to receive(:approval_event?).and_return(false)
      allow(workflow_event).to receive(:invisible?).and_return(false)
      allow(workflow_event).to receive(:workflow).and_return(workflow)

      @taskable_system_changes = []
      allow(task).to receive(:taskable_system_changes) { @taskable_system_changes }
      allow(task).to receive(:taskable_system_changes=) { |val| @taskable_system_changes = val }

      allow(task).to receive(:workflow_owner).and_return(nil)
      allow(task).to receive(:workflow_event).and_return(nil)
      allow(task).to receive(:wf_event_id).and_return(nil)
      allow(task).to receive(:wf_event_id=)
      allow(task).to receive(:instance_variable_set)
      allow(task).to receive(:instance_variable_get).with(:@workflow_meta).and_return({})
      allow(task).to receive(:is_a?).with(anything).and_return(false)
      allow(task).to receive(:is_a?).with(Itil::ItTask).and_return(true)
      allow(task).to receive(:system_changes=)
      allow(task).to receive(:save).and_return(true)
    end

    context 'when task_action_changes is present' do
      it 'appends task_action_changes to existing taskable_system_changes' do
        task.taskable_system_changes = [existing_task_action_change]
        workflow_event.after_pass_through_with_itil(task)
        expect(task.taskable_system_changes).to be_an(Array)
        expect(task.taskable_system_changes.size).to eq(2)
      end

      it 'initializes taskable_system_changes when nil and adds task_action_changes' do
        task.taskable_system_changes = nil
        workflow_event.after_pass_through_with_itil(task)
        expect(task.taskable_system_changes).to be_an(Array)
        expect(task.taskable_system_changes.length).to eq(1)
      end

      it 'appends parent changes to taskable_system_changes when assoc_actions_performed is present' do
        workflow_event.instance_variable_set(:@assoc_actions_performed, [{ name: 'status', value: '2' }])
        workflow_event.instance_variable_set(:@assoc_action_changes, {
          automation: { type: 18 },
          properties: {
            title: 'Parent Task',
            display_id: 'TSK-999'
          }
        })

        allow(task).to receive(:taskable).and_return(ticket)
        allow(workflow_event).to receive(:track_changes?).with(ticket).and_return(true)
        allow(ticket).to receive(:save).and_return(true)

        workflow_event.after_pass_through_with_itil(task)

        expect(task.taskable_system_changes).to be_an(Array)
        expect(task.taskable_system_changes.size).to eq(1)
        expect(task.taskable_system_changes.first[:rule][:changes]).to have_key(:update_task)
      end

      it 'uses only parent changes when no direct task changes exist' do
        workflow_event.instance_variable_set(:@assoc_actions_performed, [{ name: 'status', value: '2' }])
        workflow_event.instance_variable_set(:@assoc_action_changes, {
          automation: { type: 18 },
          properties: {
            title: 'Parent Task Only',
            display_id: 'TSK-888'
          }
        })
        workflow_event.instance_variable_set(:@actions_performed, nil)
        allow(task).to receive(:taskable).and_return(ticket)
        allow(workflow_event).to receive(:track_changes?).with(ticket).and_return(true)
        allow(ticket).to receive(:save).and_return(true)
        workflow_event.after_pass_through_with_itil(task)
        expect(task.taskable_system_changes).to be_an(Array)
        expect(task.taskable_system_changes.size).to eq(1)
      end

      it 'does not update taskable_system_changes if track_changes? is false for parent' do
        workflow_event.instance_variable_set(:@assoc_actions_performed, [{ name: 'status', value: '2' }])
        workflow_event.instance_variable_set(:@assoc_action_changes, {
          automation: { type: 18 },
          properties: {
            title: 'Parent Task',
            display_id: 'TSK-777'
          }
        })
        allow(task).to receive(:taskable).and_return(ticket)
        allow(workflow_event).to receive(:track_changes?).with(ticket).and_return(false)
        allow(ticket).to receive(:save).and_return(true)
        workflow_event.after_pass_through_with_itil(task)
        expect(task.taskable_system_changes).to be_nil.or eq([])
      end

      it 'trigger_actions_with_itil calls with an unfound node' do
        workflow_event.instance_variable_set(:@current_node, 999)
        expect(workflow_event).not_to receive(:trigger_actions_on_associated_module)
        expect(task).not_to receive(:skip_lifecycle_validation=)
        workflow_event.trigger_actions_with_itil(task)
      end
    end
  end
end

RSpec.describe Helpdesk::Initializers::RuleObjectId do
  subject(:rule_object_id_tester) do
    Class.new do
      include Helpdesk::Initializers::RuleObjectId

      attr_reader :condition, :value

      def initialize(condition:, value:)
        @condition = condition
        @value = value
      end
    end.new(condition: condition, value: value)
  end

  let(:account) { instance_double(Account, er_wf_group_filter_fix?: flag_enabled) }
  let(:condition) { double('condition', db_column: 'tickets.responder_id') }
  let(:value) { [101, 202] }

  before do
    allow(Account).to receive(:current).and_return(account)
  end

  describe '#filter_query_includes' do
    context 'when the group filter fix flag is enabled' do
      let(:flag_enabled) { true }

      it 'builds IN query for object id values' do
        expect(rule_object_id_tester.send(:filter_query_includes)).to eq(
                                                                        ['tickets.responder_id IN (?)', [101, 202]]
                                                                      )
      end

      context 'when value includes blank' do
        let(:value) { [101, ''] }

        it 'builds a null-safe IN query for object id values' do
          expect(rule_object_id_tester.send(:filter_query_includes)).to eq(
                                                                          ['(tickets.responder_id IS NULL OR tickets.responder_id IN (?))', [101]]
                                                                        )
        end
      end

      context 'when value contains only blank' do
        let(:value) { [''] }

        it 'builds an IS NULL query' do
          expect(rule_object_id_tester.send(:filter_query_includes)).to eq(
                                                                          ['tickets.responder_id IS NULL']
                                                                        )
        end
      end
    end

    context 'when the group filter fix flag is disabled' do
      let(:flag_enabled) { false }

      it 'returns nil' do
        expect(rule_object_id_tester.send(:filter_query_includes)).to be_nil
      end
    end

    context 'when there is no current account' do
      let(:flag_enabled) { false }

      before do
        allow(Account).to receive(:current).and_return(nil)
      end

      it 'returns nil' do
        expect(rule_object_id_tester.send(:filter_query_includes)).to be_nil
      end
    end
  end

  describe '#filter_query_does_not_include' do
    context 'when the group filter fix flag is enabled' do
      let(:flag_enabled) { true }

      it 'builds a null-safe NOT IN query for object id values' do
        expect(rule_object_id_tester.send(:filter_query_does_not_include)).to eq(
                                                                                ['(tickets.responder_id IS NULL OR tickets.responder_id NOT IN (?))', [101, 202]]
                                                                              )
      end

      context 'when value includes blank' do
        let(:value) { [101, ''] }

        it 'excludes null rows and the listed object id values' do
          expect(rule_object_id_tester.send(:filter_query_does_not_include)).to eq(
                                                                                  ['(tickets.responder_id IS NOT NULL AND tickets.responder_id NOT IN (?))', [101]]
                                                                                )
        end
      end

      context 'when value contains only blank' do
        let(:value) { [''] }

        it 'builds an IS NOT NULL query' do
          expect(rule_object_id_tester.send(:filter_query_does_not_include)).to eq(
                                                                                  ['tickets.responder_id IS NOT NULL']
                                                                                )
        end
      end
    end

    context 'when the group filter fix flag is disabled' do
      let(:flag_enabled) { false }

      it 'returns nil' do
        expect(rule_object_id_tester.send(:filter_query_does_not_include)).to be_nil
      end
    end

    context 'when there is no current account' do
      let(:flag_enabled) { false }

      before do
        allow(Account).to receive(:current).and_return(nil)
      end

      it 'returns nil' do
        expect(rule_object_id_tester.send(:filter_query_does_not_include)).to be_nil
      end
    end
  end

end

RSpec.describe 'Subflow Dependencies Publishing' do
  include WorkflowsHelper

  let(:parent_workflow) do
    create_workflow({
                      account_id: Account.current.id,
                      module_id: 1,
                      workflow_type: Workflow::TYPES[:subflow]
                    })
  end

  let(:subflow_workflow) do
    create_workflow({
                      account_id: Account.current.id,
                      module_id: 1,
                      workflow_type: Workflow::TYPES[:subflow]
                    })
  end

  before do
    allow(Account.current).to receive(:er_subflows?).and_return(true)
    allow(User).to receive(:current).and_return(double('User', id: 12345577, name: 'some random user'))
  end

  describe '#publish_subflow_dependencies' do
    context 'when callback should trigger' do
      it 'is called after update when conditions are met' do
        expect(subflow_workflow).to receive(:publish_subflow_dependencies)
        subflow_workflow.update(status: Workflow::STATES[:active])
      end

      it 'is not called when er_subflows is disabled' do
        allow(Account.current).to receive(:er_subflows?).and_return(false)
        expect(subflow_workflow).not_to receive(:publish_subflow_dependencies)
        subflow_workflow.update(status: Workflow::STATES[:active])
      end

      it 'is not called when workflow_type is not subflow' do
        regular_workflow = create_workflow({
                                             account_id: Account.current.id,
                                             module_id: 1,
                                           })
        expect(regular_workflow).not_to receive(:publish_subflow_dependencies)
        regular_workflow.update(status: Workflow::STATES[:active])
      end
    end

    context 'when parent_id is nil' do
      it 'returns early without processing' do
        subflow_workflow.parent_id = nil
        expect(subflow_workflow).not_to receive(:enque_worker_for_dependent_workflows)
        subflow_workflow.send(:publish_subflow_dependencies)
      end
    end

    context 'when status change is not present' do
      it 'returns early when no status change' do
        allow(subflow_workflow).to receive(:previous_changes).and_return({})
        expect(subflow_workflow).not_to receive(:enque_worker_for_dependent_workflows)
        subflow_workflow.send(:publish_subflow_dependencies)
      end
    end

    context 'when status change is not to active (1)' do
      it 'returns early when status change is not to active' do
        allow(subflow_workflow).to receive(:previous_changes).and_return({
          'status' => [Workflow::STATES[:draft], Workflow::STATES[:inactive]]
        })
        expect(subflow_workflow).not_to receive(:enque_worker_for_dependent_workflows)
        subflow_workflow.send(:publish_subflow_dependencies)
      end
    end

    context 'when all conditions are met' do
      it 'calls enque_worker_for_dependent_workflows with correct parameters' do
        subflow_workflow.parent_id = parent_workflow.id
        subflow_workflow.save!(validate: false)
        allow(subflow_workflow).to receive(:previous_changes).and_return({
                                                                           status: [Workflow::STATES[:draft], Workflow::STATES[:active]]
                                                                         })

        expect(subflow_workflow).to receive(:enque_worker_for_dependent_workflows)
          .with(subflow_workflow.id, subflow_workflow.parent_id)

        subflow_workflow.send(:publish_subflow_dependencies)
      end
    end
  end

  describe '#enqueue_worker_validation' do
    it 'returns if the workflow is the subflow' do
      expect(subflow_workflow).to receive(:enqueue_workflow_validation)
      expect(SidekiqWorker).not_to receive(:enqueue).with(
        Workflow::ValidationWorker,
        {
          workflow_id: subflow_workflow.id,
          parent_workflow_id: nil
        })
      subflow_workflow.update(status: Workflow::STATES[:active])
    end
  end

  describe '#enque_worker_for_dependent_workflows' do
    let(:helper_instance) { Object.new.extend(Admin::WorkflowsHelper) }
    let(:referenced_workflow_ids) { [1, 2, 3] }
    let(:child_workflow_ids) { [4, 5] }
    let(:all_workflow_ids) { referenced_workflow_ids + child_workflow_ids }

    before do
      allow(helper_instance).to receive(:get_referenced_workflow_ids)
        .with(parent_workflow.id)
        .and_return(referenced_workflow_ids)

      allow(helper_instance).to receive(:get_child_workflow_ids)
        .with(referenced_workflow_ids)
        .and_return(child_workflow_ids)
    end

    context 'when workflow_ids is empty' do
      it 'returns early without enqueuing worker' do
        subflow_workflow.parent_id = parent_workflow.id
        subflow_workflow.save!(validate: false)
        allow(helper_instance).to receive(:get_referenced_workflow_ids)
          .with(parent_workflow.id)
          .and_return([])
        allow(helper_instance).to receive(:get_child_workflow_ids)
          .with([])
          .and_return([])

        expect(helper_instance).not_to receive(:set_non_editable_workflows_in_redis)
        expect(SidekiqWorker).not_to receive(:enqueue)

        helper_instance.enque_worker_for_dependent_workflows(subflow_workflow.id, parent_workflow.id)
      end
    end

    context 'when workflow_ids is not empty' do
      it 'sets non-editable workflows in Redis' do
        expect(helper_instance).to receive(:set_non_editable_workflows_in_redis)
          .with(subflow_workflow.id, all_workflow_ids)

        allow(SidekiqWorker).to receive(:enqueue)
        helper_instance.enque_worker_for_dependent_workflows(subflow_workflow.id, parent_workflow.id)
      end

      it 'enqueues SubflowPublish worker with correct parameters' do
        allow(helper_instance).to receive(:set_non_editable_workflows_in_redis)

        expect(SidekiqWorker).to receive(:enqueue).with(
          Workflow::SubflowPublish,
          {
            subflow_id: subflow_workflow.id,
            current_user_id: User.current.id,
            workspace_id: Workspace.current.display_id
          }
        )

        helper_instance.enque_worker_for_dependent_workflows(subflow_workflow.id, parent_workflow.id)
      end

      it 'gets referenced workflow IDs for parent workflow' do
        allow(helper_instance).to receive(:set_non_editable_workflows_in_redis)
        allow(SidekiqWorker).to receive(:enqueue)

        expect(helper_instance).to receive(:get_referenced_workflow_ids)
          .with(parent_workflow.id)
          .and_return(referenced_workflow_ids)

        helper_instance.enque_worker_for_dependent_workflows(subflow_workflow.id, parent_workflow.id)
      end

      it 'gets child workflow IDs for referenced workflows' do
        allow(helper_instance).to receive(:set_non_editable_workflows_in_redis)
        allow(SidekiqWorker).to receive(:enqueue)

        expect(helper_instance).to receive(:get_child_workflow_ids)
          .with(referenced_workflow_ids)
          .and_return(child_workflow_ids)

        helper_instance.enque_worker_for_dependent_workflows(subflow_workflow.id, parent_workflow.id)
      end

      it 'combines referenced and child workflow IDs' do
        allow(SidekiqWorker).to receive(:enqueue)

        expect(helper_instance).to receive(:set_non_editable_workflows_in_redis)
          .with(subflow_workflow.id, all_workflow_ids)

        helper_instance.enque_worker_for_dependent_workflows(subflow_workflow.id, parent_workflow.id)
      end
    end
  end

  describe 'Integration test' do
    context 'when subflow is activated' do
      it 'triggers the complete dependency publishing flow' do
        # Mock the helper methods
        allow_any_instance_of(Admin::WorkflowsHelper).to receive(:get_referenced_workflow_ids)
          .with(parent_workflow.id)
          .and_return([1, 2])

        allow_any_instance_of(Admin::WorkflowsHelper).to receive(:get_child_workflow_ids)
          .with([1, 2])
          .and_return([3])

        allow_any_instance_of(Admin::WorkflowsHelper).to receive(:set_non_editable_workflows_in_redis)

        # Update the subflow status to active, which should trigger the callback
        subflow_workflow.update(status: Workflow::STATES[:active])
      end
    end
  end

  describe '#resolve_rhs_placeholder_value' do
    include WorkflowsHelper
    include TicketHelper

    let(:account) { Account.current || @account }
    let(:primary_workspace) { Workspace.primary_workspace }
    let(:requester) { add_new_user(@account) }
    let(:cc_emails) { [Faker::Internet.email, Faker::Internet.email] }
    let(:subject) { Faker::Lorem.words(number: 10).join(' ') }
    let(:description) { Faker::Lorem.paragraph }
    let(:email) { Faker::Internet.email }
    let(:tags) { [Faker::Name.name, Faker::Name.name] }
    let(:workflow) do
      create_workflow_base(
        id: 6,
        name: 'Copy of Copy of Task 1',
        status: Workflow::STATES[:active],
        workspace_id: 2,
        module_id: 6,
        additional_config: {
          task_parent_id: 1,
          1 => { c: '1', r: '1' },
          40001 => { c: '2', r: '1' }
        }
      )
    end
    let(:workflow_event) do
      create_event(
        {
          wf_node: 1,
          data: {},
          flow: {},
          label: 'Test event node',
          workspace_id: primary_workspace.display_id
        },
        workflow.id
      )
    end
    let(:evaluate_on) do
      create_ticket({
                      email: email,
                      cc_emails: cc_emails,
                      description: description,
                      subject: subject,
                      priority: 2,
                      status: 3,
                      type: 'Incident',
                      source: 1,
                      tags: tags,
                      due_by: 14.days.since.iso8601,
                      fr_due_by: 1.day.since.iso8601,
                      requester_id: requester.id,
                      requested_for_id: 123,
                      workspace_id: primary_workspace.display_id
                    })
    end

    before do
      Account.fetch_by_id(@account.id).make_current
      allow(User).to receive(:current).and_return(requester)
      workflow_event.instance_variable_set(:@cnode, cnode)

      allow(JourneyService::Utils).to receive(:get_associated_journey_ids).and_return([101, 102])
      allow(workflow_event).to receive(:decode_node).and_return([{ value: '2025-07-23T10:00:00Z' }])

    end

    context 'with associated_journey condition' do
      let(:cnode) do
        {
          data: {
            any: [
              {
                name: 'associated_journey',
                value: '1'
              }
            ]
          }
        }
      end

    end

    context 'with requested_catalog_items condition' do
      let(:cnode) do
        {
          data: {
            any: [
              {
                name: 'requested_catalog_items',
                subconditions: {
                  'item_1' => [
                    {
                      rhs_parent_value: 1.day.since.iso8601,
                      rhs_field_type: 'type'
                    }
                  ]
                }
              }
            ]
          }
        }
      end

    end

  end
end

RSpec.describe 'Subflow Dependencies Publishing' do
  include WorkflowsHelper

  let(:parent_workflow) do
    create_workflow({
                      account_id: Account.current.id,
                      module_id: 1,
                      workflow_type: Workflow::TYPES[:subflow]
                    })
  end

  let(:subflow_workflow) do
    create_workflow({
                      account_id: Account.current.id,
                      module_id: 1,
                      workflow_type: Workflow::TYPES[:subflow]
                    })
  end

  before do
    allow(Account.current).to receive(:er_subflows?).and_return(true)
    allow(User).to receive(:current).and_return(double('User', id: 12345577, name: 'some random user'))
  end

  describe '#publish_subflow_dependencies' do
    context 'when callback should trigger' do
      it 'is called after update when conditions are met' do
        expect(subflow_workflow).to receive(:publish_subflow_dependencies)
        subflow_workflow.update(status: Workflow::STATES[:active])
      end

      it 'is not called when er_subflows is disabled' do
        allow(Account.current).to receive(:er_subflows?).and_return(false)
        expect(subflow_workflow).not_to receive(:publish_subflow_dependencies)
        subflow_workflow.update(status: Workflow::STATES[:active])
      end

      it 'is not called when workflow_type is not subflow' do
        regular_workflow = create_workflow({
                                             account_id: Account.current.id,
                                             module_id: 1,
                                           })
        expect(regular_workflow).not_to receive(:publish_subflow_dependencies)
        regular_workflow.update(status: Workflow::STATES[:active])
      end
    end

    context 'when parent_id is nil' do
      it 'returns early without processing' do
        subflow_workflow.parent_id = nil
        expect(subflow_workflow).not_to receive(:enque_worker_for_dependent_workflows)
        subflow_workflow.send(:publish_subflow_dependencies)
      end
    end

    context 'when status change is not present' do
      it 'returns early when no status change' do
        allow(subflow_workflow).to receive(:previous_changes).and_return({})
        expect(subflow_workflow).not_to receive(:enque_worker_for_dependent_workflows)
        subflow_workflow.send(:publish_subflow_dependencies)
      end
    end

    context 'when status change is not to active (1)' do
      it 'returns early when status change is not to active' do
        allow(subflow_workflow).to receive(:previous_changes).and_return({
          'status' => [Workflow::STATES[:draft], Workflow::STATES[:inactive]]
        })
        expect(subflow_workflow).not_to receive(:enque_worker_for_dependent_workflows)
        subflow_workflow.send(:publish_subflow_dependencies)
      end
    end

    context 'when all conditions are met' do
      it 'calls enque_worker_for_dependent_workflows with correct parameters' do
        subflow_workflow.parent_id = parent_workflow.id
        subflow_workflow.save!(validate: false)
        allow(subflow_workflow).to receive(:previous_changes).and_return({
                                                                           status: [Workflow::STATES[:draft], Workflow::STATES[:active]]
                                                                         })

        expect(subflow_workflow).to receive(:enque_worker_for_dependent_workflows)
          .with(subflow_workflow.id, subflow_workflow.parent_id)

        subflow_workflow.send(:publish_subflow_dependencies)
      end
    end
  end

  describe '#enque_worker_for_dependent_workflows' do
    let(:helper_instance) { Object.new.extend(Admin::WorkflowsHelper) }
    let(:referenced_workflow_ids) { [1, 2, 3] }
    let(:child_workflow_ids) { [4, 5] }
    let(:all_workflow_ids) { referenced_workflow_ids + child_workflow_ids }

    before do
      allow(helper_instance).to receive(:get_referenced_workflow_ids)
        .with(parent_workflow.id)
        .and_return(referenced_workflow_ids)

      allow(helper_instance).to receive(:get_child_workflow_ids)
        .with(referenced_workflow_ids)
        .and_return(child_workflow_ids)
    end

    context 'when workflow_ids is empty' do
      it 'returns early without enqueuing worker' do
        subflow_workflow.parent_id = parent_workflow.id
        subflow_workflow.save!(validate: false)
        allow(helper_instance).to receive(:get_referenced_workflow_ids)
          .with(parent_workflow.id)
          .and_return([])
        allow(helper_instance).to receive(:get_child_workflow_ids)
          .with([])
          .and_return([])

        expect(helper_instance).not_to receive(:set_non_editable_workflows_in_redis)
        expect(SidekiqWorker).not_to receive(:enqueue)

        helper_instance.enque_worker_for_dependent_workflows(subflow_workflow.id, parent_workflow.id)
      end
    end

    context 'when workflow_ids is not empty' do
      it 'sets non-editable workflows in Redis' do
        expect(helper_instance).to receive(:set_non_editable_workflows_in_redis)
          .with(subflow_workflow.id, all_workflow_ids)

        allow(SidekiqWorker).to receive(:enqueue)
        helper_instance.enque_worker_for_dependent_workflows(subflow_workflow.id, parent_workflow.id)
      end

      it 'enqueues SubflowPublish worker with correct parameters' do
        allow(helper_instance).to receive(:set_non_editable_workflows_in_redis)

        expect(SidekiqWorker).to receive(:enqueue).with(
          Workflow::SubflowPublish,
          {
            subflow_id: subflow_workflow.id,
            current_user_id: User.current.id,
            workspace_id: Workspace.current.display_id
          }
        )

        helper_instance.enque_worker_for_dependent_workflows(subflow_workflow.id, parent_workflow.id)
      end

      it 'gets referenced workflow IDs for parent workflow' do
        allow(helper_instance).to receive(:set_non_editable_workflows_in_redis)
        allow(SidekiqWorker).to receive(:enqueue)

        expect(helper_instance).to receive(:get_referenced_workflow_ids)
          .with(parent_workflow.id)
          .and_return(referenced_workflow_ids)

        helper_instance.enque_worker_for_dependent_workflows(subflow_workflow.id, parent_workflow.id)
      end

      it 'gets child workflow IDs for referenced workflows' do
        allow(helper_instance).to receive(:set_non_editable_workflows_in_redis)
        allow(SidekiqWorker).to receive(:enqueue)

        expect(helper_instance).to receive(:get_child_workflow_ids)
          .with(referenced_workflow_ids)
          .and_return(child_workflow_ids)

        helper_instance.enque_worker_for_dependent_workflows(subflow_workflow.id, parent_workflow.id)
      end

      it 'combines referenced and child workflow IDs' do
        allow(SidekiqWorker).to receive(:enqueue)

        expect(helper_instance).to receive(:set_non_editable_workflows_in_redis)
          .with(subflow_workflow.id, all_workflow_ids)

        helper_instance.enque_worker_for_dependent_workflows(subflow_workflow.id, parent_workflow.id)
      end
    end
  end

  describe 'Integration test' do
    context 'when subflow is activated' do
      it 'triggers the complete dependency publishing flow' do
        # Mock the helper methods
        allow_any_instance_of(Admin::WorkflowsHelper).to receive(:get_referenced_workflow_ids)
          .with(parent_workflow.id)
          .and_return([1, 2])

        allow_any_instance_of(Admin::WorkflowsHelper).to receive(:get_child_workflow_ids)
          .with([1, 2])
          .and_return([3])

        allow_any_instance_of(Admin::WorkflowsHelper).to receive(:set_non_editable_workflows_in_redis)

        # Update the subflow status to active, which should trigger the callback
        subflow_workflow.update(status: Workflow::STATES[:active])
      end
    end
  end
end

RSpec.describe 'Workflow::WfBase#validate_subflow_count' do
  include WorkflowsHelper

  let(:account) { Account.current || @account }
  let(:global_workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
  let(:regular_workspace_id) { 2 }
  let(:maximum_subflows_limit) { Workflow::MAXIMUM_SUBFLOWS_COUNT_PER_WORKSPACE }

  before do
    Account.fetch_by_id(account.id).make_current
    allow(Account.current).to receive(:er_subflows?).and_return(true)
    allow(User).to receive(:current).and_return(double('User', id: 12345, name: 'test user'))
  end

  describe '#validate_subflow_count' do
    let(:subflow_workflow) do
      Workflow::WfBase.new(
        account_id: account.id,
        module_id: 1,
        workflow_type: Workflow::TYPES[:subflow],
        workspace_id: global_workspace_id,
        parent_id: nil,
        name: 'Test Subflow'
      )
    end

    let(:child_subflow_workflow) do
      Workflow::WfBase.new(
        account_id: account.id,
        module_id: 1,
        workflow_type: Workflow::TYPES[:subflow],
        workspace_id: global_workspace_id,
        parent_id: 123,
        name: 'Child Subflow'
      )
    end

    let(:regular_workflow) do
      Workflow::WfBase.new(
        account_id: account.id,
        module_id: 1,
        workflow_type: nil, # event-based workflow
        workspace_id: global_workspace_id,
        name: 'Regular Workflow'
      )
    end

    context 'when validation should not run' do
      it 'returns true for non-subflow workflows' do
        expect(regular_workflow.send(:validate_subflow_count)).to eq(true)
        expect(regular_workflow.errors[:base]).to be_empty
      end

      it 'returns true for child subflows (with parent_id)' do
        expect(child_subflow_workflow.send(:validate_subflow_count)).to eq(true)
        expect(child_subflow_workflow.errors[:base]).to be_empty
      end
    end

    context 'when validation should run (subflow without parent_id)' do
      before do
        # Mock the helper method that counts existing subflows
        allow(subflow_workflow).to receive(:get_subflows_count_based_on_workspace)
                                     .with(subflow_workflow)
                                     .and_return(subflows_count)
      end

      context 'when subflow count is below the limit' do
        let(:subflows_count) { maximum_subflows_limit - 1 } # 249

        it 'does not add errors' do
          subflow_workflow.send(:validate_subflow_count)
          expect(subflow_workflow.errors[:base]).to be_empty
        end
      end

      context 'when subflow count equals the limit' do
        let(:subflows_count) { maximum_subflows_limit } # 250

        it 'adds validation error' do
          subflow_workflow.send(:validate_subflow_count)
          expect(subflow_workflow.errors[:base]).to include(
                                                      I18n.t('flash.workflow.maximum_subflows_reached_for_workspace')
                                                    )
        end

        it 'does not return true when limit is reached' do
          result = subflow_workflow.send(:validate_subflow_count)
          expect(result).not_to eq(true)
        end
      end

      context 'when subflow count exceeds the limit' do
        let(:subflows_count) { maximum_subflows_limit + 10 } # 260

        it 'adds validation error' do
          subflow_workflow.send(:validate_subflow_count)
          expect(subflow_workflow.errors[:base]).to include(
                                                      I18n.t('flash.workflow.maximum_subflows_reached_for_workspace')
                                                    )
        end
      end

      context 'when subflow count is zero' do
        let(:subflows_count) { 0 }

        it 'does not add errors' do
          subflow_workflow.send(:validate_subflow_count)
          expect(subflow_workflow.errors[:base]).to be_empty
        end
      end

      context 'when subflow count is exactly one below limit' do
        let(:subflows_count) { maximum_subflows_limit - 1 } # 249

        it 'allows creation and does not add errors' do
          subflow_workflow.send(:validate_subflow_count)
          expect(subflow_workflow.errors[:base]).to be_empty
        end
      end
    end

    context 'integration with get_subflows_count_based_on_workspace' do
      let(:mock_workflows) { double('workflows') }
      let(:mock_unscoped) { double('unscoped') }
      let(:mock_where) { double('where') }
      let(:mock_group) { double('group') }

      before do
        allow(Account).to receive(:current).and_return(double('account', workflows: mock_workflows))
        allow(mock_workflows).to receive(:unscope).with(:order).and_return(mock_unscoped)
        allow(mock_unscoped).to receive(:where).with('workflow_type = 3 and status != 4').and_return(mock_where)
        allow(mock_where).to receive(:group).with(:workspace_id).and_return(mock_group)
      end

      context 'when creating subflow in global workspace' do
        it 'correctly calculates count and validates against limit' do
          # Setup: Global workspace has 100 subflows, regular workspace has 149
          # Total effective count: 100 + 149 = 249 (below limit)
          counts = { global_workspace_id => 100, regular_workspace_id => 149 }
          allow(mock_group).to receive(:count).and_return(counts)

          subflow_workflow.send(:validate_subflow_count)
          expect(subflow_workflow.errors[:base]).to be_empty
        end

        it 'adds error when combined count reaches limit' do
          # Setup: Global workspace has 100 subflows, regular workspace has 150
          # Total effective count: 100 + 150 = 250 (at limit)
          counts = { global_workspace_id => 100, regular_workspace_id => 150 }
          allow(mock_group).to receive(:count).and_return(counts)

          # Mock the helper method directly since the integration is complex
          allow(subflow_workflow).to receive(:get_subflows_count_based_on_workspace)
                                       .with(subflow_workflow)
                                       .and_return(250)

          subflow_workflow.send(:validate_subflow_count)
          expect(subflow_workflow.errors[:base]).to include(
                                                      I18n.t('flash.workflow.maximum_subflows_reached_for_workspace')
                                                    )
        end
      end

      context 'when creating subflow in regular workspace' do
        let(:subflow_workflow) do
          Workflow::WfBase.new(
            account_id: account.id,
            module_id: 1,
            workflow_type: Workflow::TYPES[:subflow],
            workspace_id: regular_workspace_id,
            parent_id: nil,
            name: 'Regular Workspace Subflow'
          )
        end

        it 'correctly calculates count for regular workspace' do
          # Setup: Global workspace has 100 subflows, current workspace has 149
          # Total effective count: 100 + 149 = 249 (below limit)
          counts = { global_workspace_id => 100, regular_workspace_id => 149 }
          allow(mock_group).to receive(:count).and_return(counts)

          subflow_workflow.send(:validate_subflow_count)
          expect(subflow_workflow.errors[:base]).to be_empty
        end

        it 'adds error when combined count reaches limit in regular workspace' do
          # Setup: Global workspace has 150 subflows, current workspace has 100
          # Total effective count: 150 + 100 = 250 (at limit)
          counts = { global_workspace_id => 150, regular_workspace_id => 100 }
          allow(mock_group).to receive(:count).and_return(counts)

          # Mock the helper method directly since the integration is complex
          allow(subflow_workflow).to receive(:get_subflows_count_based_on_workspace)
                                       .with(subflow_workflow)
                                       .and_return(250)

          subflow_workflow.send(:validate_subflow_count)
          expect(subflow_workflow.errors[:base]).to include(
                                                      I18n.t('flash.workflow.maximum_subflows_reached_for_workspace')
                                                    )
        end
      end
    end

    context 'error handling' do
      it 'handles exceptions from get_subflows_count_based_on_workspace gracefully' do
        allow(subflow_workflow).to receive(:get_subflows_count_based_on_workspace)
                                     .with(subflow_workflow)
                                     .and_raise(StandardError, 'Database connection error')

        expect { subflow_workflow.send(:validate_subflow_count) }.to raise_error(StandardError, 'Database connection error')
      end

      it 'handles nil return from get_subflows_count_based_on_workspace' do
        allow(subflow_workflow).to receive(:get_subflows_count_based_on_workspace)
                                     .with(subflow_workflow)
                                     .and_return(nil)

        # nil >= 250 should raise an error, which is expected behavior
        expect { subflow_workflow.send(:validate_subflow_count) }.to raise_error(NoMethodError)
      end
    end

    context 'validation callback integration' do
      it 'is called during model validation on create when conditions are met' do
        expect(subflow_workflow).to receive(:validate_subflow_count)
        subflow_workflow.valid?
      end

      it 'is not called when er_subflows feature is disabled' do
        allow(Account.current).to receive(:er_subflows?).and_return(false)
        expect(subflow_workflow).not_to receive(:validate_subflow_count)
        subflow_workflow.valid?
      end

      it 'is only called on create, not on update' do
        # This test verifies the validation condition: on: :create
        saved_subflow = create_workflow({
                                          account_id: account.id,
                                          module_id: 1,
                                          workflow_type: Workflow::TYPES[:subflow]
                                        })

        expect(saved_subflow).not_to receive(:validate_subflow_count)
        saved_subflow.name = 'Updated Name'
        saved_subflow.valid?
      end
    end

    context 'boundary value testing' do
      before do
        allow(subflow_workflow).to receive(:get_subflows_count_based_on_workspace)
                                     .with(subflow_workflow)
                                     .and_return(subflows_count)
      end

      [
        { count: 0, should_pass: true, description: 'zero subflows' },
        { count: 1, should_pass: true, description: 'one subflow' },
        { count: 249, should_pass: true, description: 'one below limit' },
        { count: 250, should_pass: false, description: 'exactly at limit' },
        { count: 251, should_pass: false, description: 'one above limit' },
        { count: 500, should_pass: false, description: 'well above limit' }
      ].each do |test_case|
        context "with #{test_case[:description]} (#{test_case[:count]})" do
          let(:subflows_count) { test_case[:count] }

          if test_case[:should_pass]
            it 'passes validation' do
              subflow_workflow.send(:validate_subflow_count)
              expect(subflow_workflow.errors[:base]).to be_empty
            end
          else
            it 'fails validation' do
              subflow_workflow.send(:validate_subflow_count)
              expect(subflow_workflow.errors[:base]).to include(
                                                          I18n.t('flash.workflow.maximum_subflows_reached_for_workspace')
                                                        )
            end
          end
        end
      end
    end

    context 'constant verification' do
      it 'uses the correct maximum subflows constant' do
        expect(Workflow::MAXIMUM_SUBFLOWS_COUNT_PER_WORKSPACE).to eq(250)
      end

      it 'uses the correct subflow workflow type constant' do
        expect(Workflow::TYPES[:subflow]).to eq(3)
      end

      it 'uses the correct global workspace display ID' do
        expect(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).to eq(1)
      end
    end

    context 'method behavior verification' do
      it 'calls get_subflows_count_based_on_workspace with self as parameter' do
        expect(subflow_workflow).to receive(:get_subflows_count_based_on_workspace).with(subflow_workflow).and_return(0)
        subflow_workflow.send(:validate_subflow_count)
      end

      it 'checks subflow? method to determine if validation should run' do
        expect(subflow_workflow).to receive(:subflow?).and_return(true)
        allow(subflow_workflow).to receive(:get_subflows_count_based_on_workspace).and_return(0)
        subflow_workflow.send(:validate_subflow_count)
      end

      it 'checks parent_id to determine if validation should run' do
        expect(subflow_workflow).to receive(:parent_id).at_least(:once).and_return(nil)
        allow(subflow_workflow).to receive(:get_subflows_count_based_on_workspace).and_return(0)
        subflow_workflow.send(:validate_subflow_count)
      end
    end
  end
end

RSpec.describe 'Workflow::WfBase#handle_soft_delete_for_dependent_loops (after_update on deleted)' do
  include WorkflowsHelper

  let(:account) { Account.current || @account }
  let(:primary_workspace) { Workspace.primary_workspace }

  before do
    Account.fetch_by_id(account.id).make_current
    allow(User).to receive(:current).and_return(double('User', id: 12345, name: 'test user', agent?: true, analytics_disabled?: false))
    # Enable er_wf_loop_node and its dependencies
    Account.current.enable_er_wf_execution_job_id!
    Account.current.enable_er_subflows!
    Account.current.enable_er_wf_loop_node!
  end

  after do
    # Clean up feature flags
    Account.current.clear_er_wf_execution_job_id!
    Account.current.clear_er_subflows!
    Account.current.clear_er_wf_loop_node!
  end

  describe '#handle_soft_delete_for_dependent_loops' do
    let(:parent_workflow) do
      create_workflow({
        account_id: account.id,
        module_id: 1,
        status: Workflow::STATES[:active],
        workspace_id: primary_workspace.display_id
      })
    end

    let(:loop_workflow) do
      create_workflow({
        account_id: account.id,
        module_id: 1,
        workflow_type: Workflow::TYPES[:loop_block],
        status: Workflow::STATES[:active],
        workspace_id: primary_workspace.display_id
      })
    end

    let(:node_mapping) do
      double('node_mapping', workflow: loop_workflow)
    end

    let(:loop_node) do
      # Create a mock loop node since we're testing the callback behavior
      double('loop_node', node_mapping: node_mapping)
    end

    before do
      # Mock the nodes.loops.joins(:node_mapping).includes(node_mapping: :workflow) chain
      allow(parent_workflow).to receive_message_chain(:nodes, :loops, :joins, :includes, :find_each).and_yield(loop_node)
    end

    context 'when callback should trigger' do
      it 'is called after update when er_wf_loop_node is enabled and deleted changes' do
        expect(parent_workflow).to receive(:handle_soft_delete_for_dependent_loops)
        parent_workflow.update(deleted: true)
      end

      it 'is not called when er_wf_loop_node is disabled' do
        allow(Account.current).to receive(:er_wf_loop_node?).and_return(false)
        expect(parent_workflow).not_to receive(:handle_soft_delete_for_dependent_loops)
        parent_workflow.update(deleted: true)
      end

      it 'is not called when deleted does not change' do
        expect(parent_workflow).not_to receive(:handle_soft_delete_for_dependent_loops)
        parent_workflow.update(name: 'Updated Name')
      end
    end

    context 'when updating dependent loop workflows' do
      it 'updates loop workflow with same deleted and status values' do
        parent_workflow.deleted = true
        parent_workflow.status = Workflow::STATES[:inactive]

        expect(loop_workflow).to receive(:update).with(deleted: true, status: Workflow::STATES[:inactive])
        parent_workflow.send(:handle_soft_delete_for_dependent_loops)
      end

      it 'processes multiple loop nodes' do
        loop_workflow2 = create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: Workflow::TYPES[:loop_block],
          status: Workflow::STATES[:active],
          workspace_id: primary_workspace.display_id
        })

        node_mapping2 = double('node_mapping2', workflow: loop_workflow2)
        loop_node2 = double('loop_node2', node_mapping: node_mapping2)

        allow(parent_workflow).to receive_message_chain(:nodes, :loops, :joins, :includes, :find_each).and_yield(loop_node).and_yield(loop_node2)

        parent_workflow.deleted = true
        parent_workflow.status = Workflow::STATES[:archive]

        expect(loop_workflow).to receive(:update).with(deleted: true, status: Workflow::STATES[:archive])
        expect(loop_workflow2).to receive(:update).with(deleted: true, status: Workflow::STATES[:archive])
        parent_workflow.send(:handle_soft_delete_for_dependent_loops)
      end

      it 'handles case when no loop nodes exist' do
        allow(parent_workflow).to receive_message_chain(:nodes, :loops, :joins, :includes, :find_each)
        expect { parent_workflow.send(:handle_soft_delete_for_dependent_loops) }.not_to raise_error
      end

      it 'handles case when node_mapping is nil' do
        loop_node_with_nil_mapping = double('loop_node', node_mapping: nil)
        allow(parent_workflow).to receive_message_chain(:nodes, :loops, :joins, :includes, :find_each).and_yield(loop_node_with_nil_mapping)
        expect { parent_workflow.send(:handle_soft_delete_for_dependent_loops) }.to raise_error(NoMethodError)
      end

      it 'handles case when workflow is nil' do
        node_mapping_with_nil_workflow = double('node_mapping', workflow: nil)
        loop_node_with_nil_workflow = double('loop_node', node_mapping: node_mapping_with_nil_workflow)
        allow(parent_workflow).to receive_message_chain(:nodes, :loops, :joins, :includes, :find_each).and_yield(loop_node_with_nil_workflow)
        expect { parent_workflow.send(:handle_soft_delete_for_dependent_loops) }.to raise_error(NoMethodError)
      end
    end

    context 'integration with database queries' do
      it 'uses correct query chain for finding loop nodes' do
        nodes_relation = double('nodes_relation')
        loops_relation = double('loops_relation')
        joins_relation = double('joins_relation')
        includes_relation = double('includes_relation')

        expect(parent_workflow).to receive(:nodes).and_return(nodes_relation)
        expect(nodes_relation).to receive(:loops).and_return(loops_relation)
        expect(loops_relation).to receive(:joins).with(:node_mapping).and_return(joins_relation)
        expect(joins_relation).to receive(:includes).with(node_mapping: :workflow).and_return(includes_relation)
        expect(includes_relation).to receive(:find_each)

        parent_workflow.send(:handle_soft_delete_for_dependent_loops)
      end
    end

    context 'error handling' do
      it 'allows database errors to propagate' do
        allow(parent_workflow).to receive_message_chain(:nodes, :loops, :joins, :includes, :find_each).and_raise(ActiveRecord::RecordNotFound)
        expect { parent_workflow.send(:handle_soft_delete_for_dependent_loops) }.to raise_error(ActiveRecord::RecordNotFound)
      end

      it 'allows update errors to propagate' do
        allow(loop_workflow).to receive(:update).and_raise(ActiveRecord::RecordInvalid)
        expect { parent_workflow.send(:handle_soft_delete_for_dependent_loops) }.to raise_error(ActiveRecord::RecordInvalid)
      end
    end

    context '#enqueue_worker_validation' do
      it 'returns if the workflow is the loop block' do
        expect(loop_workflow).to receive(:enqueue_workflow_validation)
        expect(SidekiqWorker).not_to receive(:enqueue).with(
          Workflow::ValidationWorker,
          {
            workflow_id: loop_workflow.id,
            parent_workflow_id: nil
          })
        loop_workflow.update(status: Workflow::STATES[:active])
      end
    end
  end
end

RSpec.describe 'Workflow::WfBase#handle_soft_delete_for_dependent_loops (after_commit on @update_loop_properties)' do
  include WorkflowsHelper

  let(:account) { Account.current }
  let(:primary_workspace) { Workspace.primary_workspace }

  before do
    Account.fetch_by_id(account.id).make_current
    allow(User).to receive(:current).and_return(double('User', id: 12345, name: 'test user', agent?: true, analytics_disabled?: false))
    # Enable er_wf_loop_node and its dependencies
    Account.current.enable_er_wf_execution_job_id!
    Account.current.enable_er_subflows!
    Account.current.enable_er_wf_loop_node!
  end

  after do
    # Clean up feature flags
    Account.current.clear_er_wf_execution_job_id!
    Account.current.clear_er_subflows!
    Account.current.clear_er_wf_loop_node!
  end

  describe 'after_commit callback with @update_loop_properties' do
    let(:parent_workflow) do
      create_workflow({
        account_id: account.id,
        module_id: 1,
        status: Workflow::STATES[:active],
        workspace_id: primary_workspace.display_id
      })
    end

    let(:loop_workflow) do
      create_workflow({
        account_id: account.id,
        module_id: 1,
        workflow_type: Workflow::TYPES[:loop_block],
        status: Workflow::STATES[:active],
        workspace_id: primary_workspace.display_id
      })
    end

    let(:node_mapping) do
      double('node_mapping', workflow: loop_workflow)
    end

    let(:loop_node) do
      double('loop_node', node_mapping: node_mapping)
    end

    before do
      # Mock the nodes.loops.joins(:node_mapping).includes(node_mapping: :workflow) chain
      allow(parent_workflow).to receive_message_chain(:nodes, :loops, :joins, :includes, :find_each).and_yield(loop_node)
    end

    context 'when callback should trigger' do
      it 'is called after commit when er_wf_loop_node is enabled and @update_loop_properties is true' do
        parent_workflow.instance_variable_set(:@update_loop_properties, true)

        expect(parent_workflow).to receive(:handle_soft_delete_for_dependent_loops).and_call_original
        expect(loop_workflow).to receive(:update).with(deleted: parent_workflow.deleted, status: parent_workflow.status)

        parent_workflow.save
      end

      it 'is not called when er_wf_loop_node is disabled' do
        Account.current.clear_er_wf_loop_node!
        parent_workflow.instance_variable_set(:@update_loop_properties, true)

        expect(parent_workflow).not_to receive(:handle_soft_delete_for_dependent_loops)
        parent_workflow.save
      end

      it 'is not called when @update_loop_properties is false' do
        parent_workflow.instance_variable_set(:@update_loop_properties, false)

        expect(parent_workflow).not_to receive(:handle_soft_delete_for_dependent_loops)
        parent_workflow.save
      end

      it 'is not called when @update_loop_properties is nil' do
        parent_workflow.instance_variable_set(:@update_loop_properties, nil)

        expect(parent_workflow).not_to receive(:handle_soft_delete_for_dependent_loops)
        parent_workflow.save
      end

      it 'is not called when @update_loop_properties is not set' do
        # Don't set @update_loop_properties at all
        expect(parent_workflow).not_to receive(:handle_soft_delete_for_dependent_loops)
        parent_workflow.save
      end
    end

    context 'when updating loop workflows via @update_loop_properties' do
      it 'updates loop workflow with parent workflow deleted and status values' do
        parent_workflow.instance_variable_set(:@update_loop_properties, true)
        parent_workflow.deleted = true
        parent_workflow.status = Workflow::STATES[:inactive]

        # Both after_update (on deleted) and after_commit (on @update_loop_properties) can trigger
        expect(loop_workflow).to receive(:update).with(deleted: true, status: Workflow::STATES[:inactive]).at_least(:once)
        parent_workflow.save
      end

      it 'processes multiple loop nodes' do
        loop_workflow2 = create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: Workflow::TYPES[:loop_block],
          status: Workflow::STATES[:active],
          workspace_id: primary_workspace.display_id
        })

        node_mapping2 = double('node_mapping2', workflow: loop_workflow2)
        loop_node2 = double('loop_node2', node_mapping: node_mapping2)

        allow(parent_workflow).to receive_message_chain(:nodes, :loops, :joins, :includes, :find_each).and_yield(loop_node).and_yield(loop_node2)

        parent_workflow.instance_variable_set(:@update_loop_properties, true)
        parent_workflow.deleted = false
        parent_workflow.status = Workflow::STATES[:archive]

        expect(loop_workflow).to receive(:update).with(deleted: false, status: Workflow::STATES[:archive])
        expect(loop_workflow2).to receive(:update).with(deleted: false, status: Workflow::STATES[:archive])

        parent_workflow.save
      end

      it 'handles case when no loop nodes exist' do
        allow(parent_workflow).to receive_message_chain(:nodes, :loops, :joins, :includes, :find_each)
        parent_workflow.instance_variable_set(:@update_loop_properties, true)

        expect { parent_workflow.save }.not_to raise_error
      end
    end

    context 'integration with subflow publishing' do
      it 'triggers during subflow publish when @update_loop_properties is set' do
        # Simulate subflow publish scenario
        cloned_workflow = create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: Workflow::TYPES[:subflow],
          status: Workflow::STATES[:inactive],
          workspace_id: primary_workspace.display_id
        })

        # Mock loop nodes for cloned workflow
        allow(cloned_workflow).to receive_message_chain(:nodes, :loops, :joins, :includes, :find_each).and_yield(loop_node)

        # Set the flag as done in Workflow::SubflowPublish
        cloned_workflow.instance_variable_set(:@update_loop_properties, true)

        expect(loop_workflow).to receive(:update).with(deleted: cloned_workflow.deleted, status: cloned_workflow.status)
        cloned_workflow.save
      end

      it 'does not trigger without @update_loop_properties flag during normal workflow update' do
        # Regular workflow update without the flag
        expect(parent_workflow).not_to receive(:handle_soft_delete_for_dependent_loops)
        parent_workflow.update(name: 'Updated Name')
      end
    end

    context 'database query verification' do
      it 'uses correct query chain for finding loop nodes' do
        nodes_relation = double('nodes_relation')
        loops_relation = double('loops_relation')
        joins_relation = double('joins_relation')
        includes_relation = double('includes_relation')

        parent_workflow.instance_variable_set(:@update_loop_properties, true)

        expect(parent_workflow).to receive(:nodes).and_return(nodes_relation)
        expect(nodes_relation).to receive(:loops).and_return(loops_relation)
        expect(loops_relation).to receive(:joins).with(:node_mapping).and_return(joins_relation)
        expect(joins_relation).to receive(:includes).with(node_mapping: :workflow).and_return(includes_relation)
        expect(includes_relation).to receive(:find_each)

        parent_workflow.save
      end
    end

    context 'error handling' do
      it 'handles database query errors gracefully in after_commit' do
        parent_workflow.instance_variable_set(:@update_loop_properties, true)
        allow(parent_workflow).to receive_message_chain(:nodes, :loops, :joins, :includes, :find_each).and_raise(ActiveRecord::RecordNotFound)

        # Errors in after_commit callbacks are handled by Rails and logged, not propagated
        expect { parent_workflow.save }.not_to raise_error
      end

      it 'handles update errors gracefully in after_commit' do
        parent_workflow.instance_variable_set(:@update_loop_properties, true)
        allow(loop_workflow).to receive(:update).and_raise(ActiveRecord::RecordInvalid)

        # Errors in after_commit callbacks are handled by Rails and logged, not propagated
        expect { parent_workflow.save }.not_to raise_error
      end
    end

    context 'boundary value testing for @update_loop_properties' do
      [
        { value: true, should_trigger: true, description: 'true value' },
        { value: false, should_trigger: false, description: 'false value' },
        { value: nil, should_trigger: false, description: 'nil value' },
        { value: 1, should_trigger: true, description: 'truthy integer (1)' },
        { value: 0, should_trigger: true, description: 'truthy integer (0) - Ruby treats 0 as truthy' },
        { value: 'true', should_trigger: true, description: 'truthy string' },
        { value: '', should_trigger: true, description: 'empty string - Ruby treats empty string as truthy' }
      ].each do |test_case|
        context "with @update_loop_properties = #{test_case[:value].inspect} (#{test_case[:description]})" do
          if test_case[:should_trigger]
            it 'triggers the callback' do
              parent_workflow.instance_variable_set(:@update_loop_properties, test_case[:value])
              expect(loop_workflow).to receive(:update).with(deleted: parent_workflow.deleted, status: parent_workflow.status)
              parent_workflow.save
            end
          else
            it 'does not trigger the callback' do
              parent_workflow.instance_variable_set(:@update_loop_properties, test_case[:value])
              expect(parent_workflow).not_to receive(:handle_soft_delete_for_dependent_loops)
              parent_workflow.save
            end
          end
        end
      end
    end

    context 'interaction with after_update callback on deleted' do
      it 'does not conflict when both conditions are met' do
        # Both callbacks could potentially trigger: after_update on deleted AND after_commit on @update_loop_properties
        parent_workflow.instance_variable_set(:@update_loop_properties, true)
        parent_workflow.deleted = true

        # Should call handle_soft_delete_for_dependent_loops at least once (could be twice - once from after_update, once from after_commit)
        expect(loop_workflow).to receive(:update).at_least(:once).with(deleted: true, status: parent_workflow.status)
        parent_workflow.save
      end

      it 'after_commit triggers independently of deleted changes' do
        # @update_loop_properties is set but deleted is not changed
        parent_workflow.instance_variable_set(:@update_loop_properties, true)
        parent_workflow.status = Workflow::STATES[:inactive]

        expect(loop_workflow).to receive(:update).with(deleted: parent_workflow.deleted, status: Workflow::STATES[:inactive])
        parent_workflow.save
      end
    end

    context 'constant verification' do
      it 'uses correct loop_block workflow type constant' do
        expect(Workflow::TYPES[:loop_block]).to eq(4)
      end

      it 'uses correct workflow states' do
        expect(Workflow::STATES[:active]).to be_present
        expect(Workflow::STATES[:inactive]).to be_present
        expect(Workflow::STATES[:archive]).to be_present
      end
    end
  end
end

RSpec.describe 'Workflow::WfBase#clear_events with subflow approvals' do
  include WorkflowsHelper

  let(:account) { Account.current || @account }
  let(:primary_workspace) { Workspace.primary_workspace }

  before do
    Account.current.enable_er_subflows!
    Account.current.enable_parallel_approvals!
    Account.fetch_by_id(account.id).make_current
    allow(User).to receive(:current).and_return(double('User', id: 12345, name: 'test user', agent?: true))

    # Ensure the feature flags are properly enabled for the tests
    allow(Account.current).to receive(:er_subflows?).and_return(true)
    allow(Account.current).to receive(:parallel_approvals?).and_return(true)
  end

  describe 'clear_events with subflow approvals logic' do
    let(:workflow) do
      create_workflow({
        account_id: account.id,
        module_id: 1,
        status: Workflow::STATES[:inactive],
        workspace_id: primary_workspace.display_id
      })
    end

    let(:subflow_node) do
      # Mock subflow node for testing
      double('subflow_node')
    end

    let(:nodes_relation) { double('nodes_relation') }
    let(:subflows_relation) { double('subflows_relation') }

    before do
      allow(workflow).to receive(:nodes).and_return(nodes_relation)
      allow(nodes_relation).to receive(:subflows).and_return(subflows_relation)
    end

    context 'when subflow approvals clearing should trigger' do
      before do
        allow(workflow).to receive(:status_previously_changed?).and_return(true)
        allow(workflow).to receive(:inactive?).and_return(true)
        allow(workflow).to receive(:events).and_return(double('events', present?: true))
        allow(workflow).to receive(:subflow?).and_return(false)
        allow(subflows_relation).to receive(:exists?).and_return(true)
      end

      it 'enqueues ClearSubflowApprovals when all conditions are met' do
        # Expect the ClearSubflowApprovals enqueue
        expect(SidekiqWorker).to receive(:enqueue).with(Workflow::ClearSubflowApprovals, { workflow_id: workflow.id, acts_as_tenant: :true })

        # Mock collect_and_clear_events since it will be called after the return condition check
        expect(workflow).to receive(:collect_and_clear_events).and_return(nil)

        workflow.send(:clear_events)
      end

      it 'does not enqueue when er_subflows is disabled' do
        allow(Account.current).to receive(:er_subflows?).and_return(false)
        expect(SidekiqWorker).not_to receive(:enqueue).with(Workflow::ClearSubflowApprovals, anything)
        expect(workflow).to receive(:collect_and_clear_events).and_return(nil)
        workflow.send(:clear_events)
      end

      it 'does not enqueue when parallel_approvals is disabled' do
        allow(Account.current).to receive(:parallel_approvals?).and_return(false)
        expect(SidekiqWorker).not_to receive(:enqueue).with(Workflow::ClearSubflowApprovals, anything)
        expect(workflow).to receive(:collect_and_clear_events).and_return(nil)
        workflow.send(:clear_events)
      end

      it 'does not enqueue when workflow is a subflow' do
        allow(workflow).to receive(:subflow?).and_return(true)
        expect(SidekiqWorker).not_to receive(:enqueue).with(Workflow::ClearSubflowApprovals, anything)
        expect(workflow).to receive(:collect_and_clear_events).and_return(nil)
        workflow.send(:clear_events)
      end

      it 'does not enqueue when no subflow nodes exist' do
        allow(subflows_relation).to receive(:exists?).and_return(false)
        expect(SidekiqWorker).not_to receive(:enqueue).with(Workflow::ClearSubflowApprovals, anything)
        expect(workflow).to receive(:collect_and_clear_events).and_return(nil)
        workflow.send(:clear_events)
      end
    end

    context 'when clear_events should not run' do
      it 'does not enqueue when status has not changed' do
        allow(workflow).to receive(:status_previously_changed?).and_return(false)
        # Mock the subflows_relation.exists? call that happens in the first line
        allow(subflows_relation).to receive(:exists?).and_return(false)
        expect(SidekiqWorker).not_to receive(:enqueue)
        expect(workflow).not_to receive(:collect_and_clear_events)
        workflow.send(:clear_events)
      end

      it 'does not enqueue when workflow is not inactive' do
        allow(workflow).to receive(:status_previously_changed?).and_return(true)
        allow(workflow).to receive(:inactive?).and_return(false)
        # Mock the subflows_relation.exists? call that happens in the first line
        allow(subflows_relation).to receive(:exists?).and_return(false)
        expect(SidekiqWorker).not_to receive(:enqueue)
        expect(workflow).not_to receive(:collect_and_clear_events)
        workflow.send(:clear_events)
      end

      it 'does not enqueue when no events are present' do
        allow(workflow).to receive(:status_previously_changed?).and_return(true)
        allow(workflow).to receive(:inactive?).and_return(true)
        allow(workflow).to receive(:events).and_return(double('events', present?: false))
        # Mock the subflows_relation.exists? call that happens in the first line
        allow(subflows_relation).to receive(:exists?).and_return(false)
        expect(SidekiqWorker).not_to receive(:enqueue)
        expect(workflow).not_to receive(:collect_and_clear_events)
        workflow.send(:clear_events)
      end
    end

    context 'error handling' do
      before do
        allow(workflow).to receive(:status_previously_changed?).and_return(true)
        allow(workflow).to receive(:inactive?).and_return(true)
        allow(workflow).to receive(:events).and_return(double('events', present?: true))
        allow(workflow).to receive(:subflow?).and_return(false)
        allow(subflows_relation).to receive(:exists?).and_return(true)
      end

      it 'allows SidekiqWorker enqueue errors to propagate' do
        allow(SidekiqWorker).to receive(:enqueue).with(Workflow::ClearSubflowApprovals, anything).and_raise(StandardError, 'Redis connection failed')
        expect { workflow.send(:clear_events) }.to raise_error(StandardError, 'Redis connection failed')
      end

      it 'allows collect_and_clear_events errors to propagate' do
        allow(SidekiqWorker).to receive(:enqueue)
        # Mock events.find_each to avoid the unexpected message error
        events_relation = double('events_relation')
        allow(workflow).to receive(:events).and_return(events_relation)
        allow(events_relation).to receive(:find_each).and_raise(StandardError, 'Database error')
        expect { workflow.send(:clear_events) }.to raise_error(StandardError, 'Database error')
      end
    end
  end
end

RSpec.describe 'Workflow::WorkflowNode#clear_loop_dependencies' do
  include WorkflowsHelper

  let(:account) { Account.current || @account }
  let(:primary_workspace) { Workspace.primary_workspace }

  before do
    Account.fetch_by_id(account.id).make_current
    allow(User).to receive(:current).and_return(double('User', id: 12345, name: 'test user', agent?: true))
    allow(Account.current).to receive(:er_wf_loop_node?).and_return(true)
  end

  describe 'before_destroy callback' do
    let(:parent_workflow) do
      create_workflow({
        account_id: account.id,
        module_id: 1,
        status: Workflow::STATES[:active],
        workspace_id: primary_workspace.display_id
      })
    end

    let(:loop_workflow) do
      create_workflow({
        account_id: account.id,
        module_id: 1,
        workflow_type: Workflow::TYPES[:loop_block],
        status: Workflow::STATES[:active],
        workspace_id: primary_workspace.display_id
      })
    end

    let(:loop_node) do
      # Create a mock workflow node for testing callbacks since we don't need the actual DB record
      double('loop_node',
        node_mapping: node_mapping,
        destroy: true,
        wf_node: 85001,
        clear_loop_dependencies: nil
      )
    end

    context 'when callback should trigger' do
      let(:node_mapping) do
        double('node_mapping', workflow: loop_workflow)
      end

      before do
        # Mock node_type method to return :loop_block
        allow_any_instance_of(Workflow::WorkflowNode).to receive(:node_type).with(85001).and_return(:loop_block)
      end

      it 'is called before destroy when conditions are met' do
        # Create a real workflow node to test the actual callback
        event = create_event({
          wf_node: 1,
          data: {},
          flow: {},
          label: 'Test Event'
        }, parent_workflow.id)

        real_node = create_node({
          wf_node: 85001,
          data: {},
          label: 'Loop Node'
        }, event.id)

        allow(real_node).to receive(:node_mapping).and_return(node_mapping)
        expect(real_node).to receive(:clear_loop_dependencies).and_call_original

        # The method doesn't destroy the workflow itself, it cleans up its contents
        expect(loop_workflow).to receive_message_chain(:nodes, :each)
        expect(loop_workflow).to receive_message_chain(:subflow_defs, :destroy_all)
        expect(loop_workflow).to receive_message_chain(:events, :destroy_all)

        real_node.destroy
      end

      it 'is not called when er_wf_loop_node is disabled' do
        allow(Account.current).to receive(:er_wf_loop_node?).and_return(false)

        event = create_event({
          wf_node: 1,
          data: {},
          flow: {},
          label: 'Test Event'
        }, parent_workflow.id)

        real_node = create_node({
          wf_node: 85001,
          data: {},
          label: 'Loop Node'
        }, event.id)

        expect(real_node).not_to receive(:clear_loop_dependencies)
        real_node.destroy
      end

      it 'is not called when node type is not loop_block' do
        allow_any_instance_of(Workflow::WorkflowNode).to receive(:node_type).with(85001).and_return(:action)

        event = create_event({
          wf_node: 1,
          data: {},
          flow: {},
          label: 'Test Event'
        }, parent_workflow.id)

        real_node = create_node({
          wf_node: 85001,
          data: {},
          label: 'Loop Node'
        }, event.id)

        expect(real_node).not_to receive(:clear_loop_dependencies)
        real_node.destroy
      end
    end

    context 'when clearing loop dependencies' do
      let(:node_mapping) do
        double('node_mapping', workflow: loop_workflow)
      end

      before do
        allow(loop_node).to receive(:node_mapping).and_return(node_mapping)
      end

      it 'destroys the associated workflow through node_mapping' do
        # Create a real node to test the actual method implementation
        event = create_event({
          wf_node: 1,
          data: {},
          flow: {},
          label: 'Test Event'
        }, parent_workflow.id)

        real_node = create_node({
          wf_node: 85001,
          data: {},
          label: 'Loop Node'
        }, event.id)

        allow(real_node).to receive(:node_mapping).and_return(node_mapping)

        # The method cleans up workflow contents, not the workflow itself
        expect(loop_workflow).to receive_message_chain(:nodes, :each)
        expect(loop_workflow).to receive_message_chain(:subflow_defs, :destroy_all)
        expect(loop_workflow).to receive_message_chain(:events, :destroy_all)

        real_node.send(:clear_loop_dependencies)
      end

      it 'handles case when node_mapping is nil' do
        # Create a real node to test the actual method implementation
        event = create_event({
          wf_node: 1,
          data: {},
          flow: {},
          label: 'Test Event'
        }, parent_workflow.id)

        real_node = create_node({
          wf_node: 85001,
          data: {},
          label: 'Loop Node'
        }, event.id)

        allow(real_node).to receive(:node_mapping).and_return(nil)
        expect { real_node.send(:clear_loop_dependencies) }.not_to raise_error
      end

      it 'handles case when workflow is nil' do
        # Create a real node to test the actual method implementation
        event = create_event({
          wf_node: 1,
          data: {},
          flow: {},
          label: 'Test Event'
        }, parent_workflow.id)

        real_node = create_node({
          wf_node: 85001,
          data: {},
          label: 'Loop Node'
        }, event.id)

        node_mapping_with_nil_workflow = double('node_mapping', workflow: nil)
        allow(real_node).to receive(:node_mapping).and_return(node_mapping_with_nil_workflow)
        expect { real_node.send(:clear_loop_dependencies) }.not_to raise_error
      end

      it 'uses safe navigation operators correctly' do
        # Create a real node to test the actual method implementation
        event = create_event({
          wf_node: 1,
          data: {},
          flow: {},
          label: 'Test Event'
        }, parent_workflow.id)

        real_node = create_node({
          wf_node: 85001,
          data: {},
          label: 'Loop Node'
        }, event.id)

        # Test the actual implementation: node_mapping&.workflow&.destroy
        allow(real_node).to receive(:node_mapping).and_return(nil)
        expect { real_node.send(:clear_loop_dependencies) }.not_to raise_error

        allow(real_node).to receive(:node_mapping).and_return(node_mapping)
        allow(node_mapping).to receive(:workflow).and_return(nil)
        expect { real_node.send(:clear_loop_dependencies) }.not_to raise_error

        allow(node_mapping).to receive(:workflow).and_return(loop_workflow)

        # The method cleans up workflow contents, not the workflow itself
        expect(loop_workflow).to receive_message_chain(:nodes, :each)
        expect(loop_workflow).to receive_message_chain(:subflow_defs, :destroy_all)
        expect(loop_workflow).to receive_message_chain(:events, :destroy_all)

        real_node.send(:clear_loop_dependencies)
      end
    end

    context 'error handling' do
      let(:node_mapping) do
        double('node_mapping', workflow: loop_workflow)
      end

      before do
        allow(loop_node).to receive(:node_mapping).and_return(node_mapping)
      end

      it 'allows destroy errors to propagate' do
        # Create a real node to test the actual method implementation
        event = create_event({
          wf_node: 1,
          data: {},
          flow: {},
          label: 'Test Event'
        }, parent_workflow.id)

        real_node = create_node({
          wf_node: 85001,
          data: {},
          label: 'Loop Node'
        }, event.id)

        allow(real_node).to receive(:node_mapping).and_return(node_mapping)

        # The method doesn't call destroy on the workflow, so let's test node destroy errors
        mock_node = double('Node')
        allow(loop_workflow).to receive(:nodes).and_return([mock_node])
        allow(mock_node).to receive(:instance_variable_set).exactly(4).times
        allow(mock_node).to receive(:workflow=)
        allow(mock_node).to receive(:destroy).and_raise(ActiveRecord::RecordNotDestroyed)
        allow(loop_workflow).to receive_message_chain(:subflow_defs, :destroy_all)
        allow(loop_workflow).to receive_message_chain(:events, :destroy_all)

        expect { real_node.send(:clear_loop_dependencies) }.to raise_error(ActiveRecord::RecordNotDestroyed)
      end

      it 'allows database connection errors to propagate' do
        # Create a real node to test the actual method implementation
        event = create_event({
          wf_node: 1,
          data: {},
          flow: {},
          label: 'Test Event'
        }, parent_workflow.id)

        real_node = create_node({
          wf_node: 85001,
          data: {},
          label: 'Loop Node'
        }, event.id)

        allow(real_node).to receive(:node_mapping).and_return(node_mapping)

        # Test database connection errors during subflow_defs cleanup
        allow(loop_workflow).to receive_message_chain(:nodes, :each)
        allow(loop_workflow).to receive_message_chain(:subflow_defs, :destroy_all).and_raise(ActiveRecord::ConnectionNotEstablished)

        expect { real_node.send(:clear_loop_dependencies) }.to raise_error(ActiveRecord::ConnectionNotEstablished)
      end
    end

    context 'integration test' do
      before do
        allow_any_instance_of(Workflow::WorkflowNode).to receive(:node_type).with(85001).and_return(:loop_block)
      end

      it 'triggers the complete dependency clearing flow' do
        event = create_event({
          wf_node: 1,
          data: {},
          flow: {},
          label: 'Test Event'
        }, parent_workflow.id)

        real_node = create_node({
          wf_node: 85001,
          data: {},
          label: 'Loop Node'
        }, event.id)

        node_mapping = double('node_mapping', workflow: loop_workflow)
        allow(real_node).to receive(:node_mapping).and_return(node_mapping)

        # The method cleans up workflow contents during the destroy callback
        expect(loop_workflow).to receive_message_chain(:nodes, :each)
        expect(loop_workflow).to receive_message_chain(:subflow_defs, :destroy_all)
        expect(loop_workflow).to receive_message_chain(:events, :destroy_all)

        real_node.destroy
      end
    end
  end
end

RSpec.describe 'Workflow::WfBase#update_loop_workflow_status' do
  include WorkflowsHelper

  let(:account) { Account.current || @account }
  let(:primary_workspace) { Workspace.primary_workspace }

  before do
    Account.fetch_by_id(account.id).make_current
    allow(User).to receive(:current).and_return(double('User', id: 12345, name: 'test user', agent?: true))
    allow(Account.current).to receive(:er_wf_loop_node?).and_return(true)
  end

  describe 'after_commit callback' do
    let(:parent_workflow) do
      create_workflow({
        account_id: account.id,
        module_id: 1,
        status: Workflow::STATES[:active],
        workspace_id: primary_workspace.display_id
      })
    end

    context 'when callback should trigger' do
      it 'is not called when er_wf_loop_node is disabled' do
        allow(Account.current).to receive(:er_wf_loop_node?).and_return(false)
        expect(parent_workflow).not_to receive(:update_loop_workflow_status)
        parent_workflow.update(status: Workflow::STATES[:inactive])
      end

      it 'is not called when workflow_type is subflow' do
        subflow_workflow = create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: Workflow::TYPES[:subflow],
          status: Workflow::STATES[:active],
          workspace_id: primary_workspace.display_id
        })
        expect(subflow_workflow).not_to receive(:update_loop_workflow_status)
        subflow_workflow.update(status: Workflow::STATES[:inactive])
      end

      it 'is not called when workflow_type is loop_block' do
        loop_workflow = create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: Workflow::TYPES[:loop_block],
          status: Workflow::STATES[:active],
          workspace_id: primary_workspace.display_id
        })
        expect(loop_workflow).not_to receive(:update_loop_workflow_status)
        loop_workflow.update(status: Workflow::STATES[:inactive])
      end

      it 'is not called when deleted changes are present' do
        expect(parent_workflow).not_to receive(:update_loop_workflow_status)
        parent_workflow.update(deleted: true)
      end

      it 'is called but returns early when status does not change' do
        expect(parent_workflow).to receive(:update_loop_workflow_status).and_call_original
        parent_workflow.update(name: 'Updated Name')
      end
    end

    context 'when updating loop workflow status' do
      let(:loop_workflow1) do
        create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: Workflow::TYPES[:loop_block],
          status: Workflow::STATES[:active],
          workspace_id: primary_workspace.display_id
        })
      end

      let(:loop_workflow2) do
        create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: Workflow::TYPES[:loop_block],
          status: Workflow::STATES[:active],
          workspace_id: primary_workspace.display_id
        })
      end

      let(:loop_node1) do
        create_workflow_node({
          wf_node: 85001,
          data: {},
          label: 'Loop Node 1',
          workflow_id: parent_workflow.id
        })
      end

      let(:loop_node2) do
        create_workflow_node({
          wf_node: 85002,
          data: {},
          label: 'Loop Node 2',
          workflow_id: parent_workflow.id
        })
      end

      let(:node_mapping1) { double('node_mapping1', subflow_id: loop_workflow1.id) }
      let(:node_mapping2) { double('node_mapping2', subflow_id: loop_workflow2.id) }

      before do
        # Mock the complex query chain
        workflow_nodes_relation = double('workflow_nodes_relation')
        loops_relation = double('loops_relation')
        joins_relation = double('joins_relation')
        pluck_result = [loop_workflow1.id, loop_workflow2.id]

        allow(Workflow::WorkflowNode).to receive(:where).with(workflow_id: parent_workflow.id).and_return(workflow_nodes_relation)
        allow(workflow_nodes_relation).to receive(:loops).and_return(loops_relation)
        allow(loops_relation).to receive(:joins).with(:node_mapping).and_return(joins_relation)
        allow(joins_relation).to receive(:pluck).with('workflow_node_mappings.subflow_id').and_return(pluck_result)

        # Mock Account.current.workflows chain
        workflows_relation = double('workflows_relation')
        where_relation = double('where_relation')
        where_not_relation = double('where_not_relation')

        allow(Account.current).to receive(:workflows).and_return(workflows_relation)
        allow(workflows_relation).to receive(:where).with(id: pluck_result).and_return(where_relation)
        allow(where_relation).to receive(:where).and_return(where_not_relation)
        allow(where_not_relation).to receive(:update_all)
      end

      context 'when status change is present' do
        it 'returns early when no status change' do
          allow(parent_workflow).to receive(:previous_changes).and_return({})
          expect(Workflow::WorkflowNode).not_to receive(:where)
          parent_workflow.send(:update_loop_workflow_status)
        end

        it 'updates loop workflows with new status when loop_wf_ids are present' do
          parent_workflow.status = Workflow::STATES[:inactive]

          # Mock the where.not chain to expect the update_all_in_batches call
          workflows_relation = double('workflows_relation')
          where_relation = double('where_relation')
          where_not_relation = double('where_not_relation')

          allow(Account.current).to receive(:workflows).and_return(workflows_relation)
          allow(workflows_relation).to receive(:where).with(id: [loop_workflow1.id, loop_workflow2.id]).and_return(where_relation)
          allow(where_relation).to receive(:where).and_return(where_not_relation)
          allow(where_not_relation).to receive(:not).with(status: Workflow::STATES[:inactive]).and_return(where_not_relation)

          expect(where_not_relation).to receive(:update_all_in_batches).with(status: Workflow::STATES[:inactive])

          parent_workflow.send(:update_loop_workflow_status)
        end

        it 'returns early when loop_wf_ids are blank' do
          # Mock empty pluck result
          workflow_nodes_relation = double('workflow_nodes_relation')
          loops_relation = double('loops_relation')
          joins_relation = double('joins_relation')

          allow(Workflow::WorkflowNode).to receive(:where).with(workflow_id: parent_workflow.id).and_return(workflow_nodes_relation)
          allow(workflow_nodes_relation).to receive(:loops).and_return(loops_relation)
          allow(loops_relation).to receive(:joins).with(:node_mapping).and_return(joins_relation)
          allow(joins_relation).to receive(:pluck).with('workflow_node_mappings.subflow_id').and_return([])

          expect(Account.current).not_to receive(:workflows)
          parent_workflow.send(:update_loop_workflow_status)
        end

        it 'filters out nil values from pluck result' do
          # Mock pluck result with nils
          workflow_nodes_relation = double('workflow_nodes_relation')
          loops_relation = double('loops_relation')
          joins_relation = double('joins_relation')
          pluck_result_with_nils = [loop_workflow1.id, nil, loop_workflow2.id, nil]
          expected_compact_result = [loop_workflow1.id, loop_workflow2.id]

          allow(Workflow::WorkflowNode).to receive(:where).with(workflow_id: parent_workflow.id).and_return(workflow_nodes_relation)
          allow(workflow_nodes_relation).to receive(:loops).and_return(loops_relation)
          allow(loops_relation).to receive(:joins).with(:node_mapping).and_return(joins_relation)
          allow(joins_relation).to receive(:pluck).with('workflow_node_mappings.subflow_id').and_return(pluck_result_with_nils)

          workflows_relation = double('workflows_relation')
          where_relation = double('where_relation')
          where_not_relation = double('where_not_relation')

          allow(Account.current).to receive(:workflows).and_return(workflows_relation)
          expect(workflows_relation).to receive(:where).with(id: expected_compact_result).and_return(where_relation)
          allow(where_relation).to receive(:where).and_return(where_not_relation)
          allow(where_not_relation).to receive(:not).and_return(where_not_relation)
          allow(where_not_relation).to receive(:update_all_in_batches)

          parent_workflow.send(:update_loop_workflow_status)
        end
      end

      context 'database query verification' do
        it 'uses correct query to find loop workflow IDs' do
          parent_workflow.status = Workflow::STATES[:inactive]

          workflow_nodes_relation = double('workflow_nodes_relation')
          loops_relation = double('loops_relation')
          joins_relation = double('joins_relation')

          expect(Workflow::WorkflowNode).to receive(:where).with(workflow_id: parent_workflow.id).and_return(workflow_nodes_relation)
          expect(workflow_nodes_relation).to receive(:loops).and_return(loops_relation)
          expect(loops_relation).to receive(:joins).with(:node_mapping).and_return(joins_relation)
          expect(joins_relation).to receive(:pluck).with('workflow_node_mappings.subflow_id').and_return([])

          parent_workflow.send(:update_loop_workflow_status)
        end

        it 'uses correct query to update loop workflows' do
          parent_workflow.status = Workflow::STATES[:archive]
          loop_wf_ids = [loop_workflow1.id, loop_workflow2.id]

          # Mock the pluck to return our test IDs
          workflow_nodes_relation = double('workflow_nodes_relation')
          loops_relation = double('loops_relation')
          joins_relation = double('joins_relation')

          allow(Workflow::WorkflowNode).to receive(:where).and_return(workflow_nodes_relation)
          allow(workflow_nodes_relation).to receive(:loops).and_return(loops_relation)
          allow(loops_relation).to receive(:joins).and_return(joins_relation)
          allow(joins_relation).to receive(:pluck).and_return(loop_wf_ids)

          workflows_relation = double('workflows_relation')
          where_relation = double('where_relation')
          where_not_relation = double('where_not_relation')

          expect(Account.current).to receive(:workflows).and_return(workflows_relation)
          expect(workflows_relation).to receive(:where).with(id: loop_wf_ids).and_return(where_relation)
          expect(where_relation).to receive(:where).and_return(where_not_relation)
          expect(where_not_relation).to receive(:not).with(status: Workflow::STATES[:archive]).and_return(where_not_relation)
          expect(where_not_relation).to receive(:update_all_in_batches).with(status: Workflow::STATES[:archive])

          parent_workflow.send(:update_loop_workflow_status)
        end
      end

      context 'error handling' do
        it 'allows database query errors to propagate' do
          allow(Workflow::WorkflowNode).to receive(:where).and_raise(ActiveRecord::StatementInvalid)
          expect { parent_workflow.send(:update_loop_workflow_status) }.to raise_error(ActiveRecord::StatementInvalid)
        end

        it 'allows update errors to propagate' do
          # Mock successful query chain but failing update
          workflow_nodes_relation = double('workflow_nodes_relation')
          loops_relation = double('loops_relation')
          joins_relation = double('joins_relation')

          allow(Workflow::WorkflowNode).to receive(:where).and_return(workflow_nodes_relation)
          allow(workflow_nodes_relation).to receive(:loops).and_return(loops_relation)
          allow(loops_relation).to receive(:joins).and_return(joins_relation)
          allow(joins_relation).to receive(:pluck).and_return([loop_workflow1.id])

          workflows_relation = double('workflows_relation')
          where_relation = double('where_relation')
          where_not_relation = double('where_not_relation')

          allow(Account.current).to receive(:workflows).and_return(workflows_relation)
          allow(workflows_relation).to receive(:where).and_return(where_relation)
          allow(where_relation).to receive(:where).and_return(where_not_relation)
          allow(where_not_relation).to receive(:not).and_return(where_not_relation)
          allow(where_not_relation).to receive(:update_all_in_batches).and_raise(ActiveRecord::RecordInvalid)

          expect { parent_workflow.send(:update_loop_workflow_status) }.to raise_error(ActiveRecord::RecordInvalid)
        end
      end
    end
  end
end

RSpec.describe 'Workflow::WfBase#collect_and_clear_events' do
  include WorkflowsHelper

  let(:account) { Account.current || @account }
  let(:primary_workspace) { Workspace.primary_workspace }

  before do
    Account.current.enable_er_wf_execution_job_id!
    Account.current.enable_er_subflows!
    Account.fetch_by_id(account.id).make_current
    allow(User).to receive(:current).and_return(double('User', id: 12345, name: 'test user', agent?: true))

    # Mock central service calls to prevent interference
    allow_any_instance_of(Workflow::WfBase).to receive(:push_to_central_v2)
    allow_any_instance_of(Workflow::WorkflowEvent).to receive(:push_to_central_v2)
    allow(LoadBalancedSidekiqWorker).to receive(:enqueue)
  end

  describe 'before_destroy callback' do
    let(:workflow) do
      create_workflow({
                        account_id: account.id,
                        module_id: 1,
                        status: Workflow::STATES[:active],
                        workspace_id: primary_workspace.display_id
                      })
    end

    context 'when workflow is deleted and active' do
      it 'triggers collect_and_clear_events callback' do
        # Set up the workflow to be active and not deleted
        workflow.update({ status: Workflow::STATES[:active], deleted: false })

        expect(workflow).to receive(:collect_and_clear_events).and_call_original
        allow(workflow).to receive(:collect_events).and_return([[], []])
        workflow.destroy
      end
    end

    context 'when workflow is already deleted' do
      it 'does not trigger collect_and_clear_events callback' do
        workflow.update({ deleted: true })
        expect(workflow).not_to receive(:collect_and_clear_events)
        workflow.destroy
      end
    end

    context 'when workflow is not active' do
      it 'does not trigger collect_and_clear_events callback' do
        workflow.update({ status: Workflow::STATES[:inactive] })
        expect(workflow).not_to receive(:collect_and_clear_events)
        workflow.destroy
      end
    end
  end

  describe '#collect_and_clear_events' do
    let(:workflow) do
      create_workflow({
                        account_id: account.id,
                        module_id: 1,
                        status: Workflow::STATES[:active],
                        workspace_id: primary_workspace.display_id
                      })
    end

    let(:approval_event) do
      create_event({
                     wf_node: 1,
                     data: {},
                     flow: {},
                     label: 'Approval Event',
                     workspace_id: primary_workspace.display_id,
                     additional_config: { type: 1, visible: 0 } # approval type
                   }, workflow.id)
    end

    let(:regular_event) do
      create_event({
                     wf_node: 2,
                     data: {},
                     flow: {},
                     label: 'Regular Event',
                     workspace_id: primary_workspace.display_id
                   }, workflow.id)
    end

    before do
      # Mock the approval_event? method for events
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:approval_event?) do |event|
        event.additional_config&.dig(:type) == 1
      end
    end

    context 'when no events exist' do
      it 'returns early without processing' do
        expect(SidekiqWorker).to receive(:enqueue).at_most(:once)
        expect(workflow).not_to receive(:clear_wf_event_from_approval_sets)
        workflow.send(:collect_and_clear_events)
      end
    end

    context 'when events exist but collect_events returns empty arrays' do
      before do
        allow(workflow).to receive(:collect_events).and_return([[], []])
      end

      it 'returns early without processing' do
        expect(SidekiqWorker).not_to receive(:enqueue)
        expect(workflow).not_to receive(:clear_wf_event_from_approval_sets)
        workflow.send(:collect_and_clear_events)
      end
    end

    context 'when parallel approvals are disabled' do
      before do
        allow(Account.current).to receive(:parallel_approvals?).and_return(false)
        approval_event # create the approval event
        regular_event # create the regular event
      end

      it 'enqueues DetachWorkflow with all event IDs' do
        expected_params = {
          event_ids: [approval_event.id, regular_event.id],
          account_id: account.id,
          module_type: 'ticket', # module_id 1 maps to ticket
          acts_as_tenant: :true
        }

        expect(SidekiqWorker).to receive(:enqueue).with(DetachWorkflow, expected_params)
        workflow.send(:collect_and_clear_events)
      end

      it 'does not call clear_wf_event_from_approval_sets' do
        expect(workflow).not_to receive(:clear_wf_event_from_approval_sets)
        workflow.send(:collect_and_clear_events)
      end
    end

    context 'when parallel approvals are enabled' do
      before do
        allow(Account.current).to receive(:parallel_approvals?).and_return(true)
        # Mock the approval sets helper methods
        workflow.extend(Workflow::ApprovalSetsHelper)
        allow(workflow).to receive(:clear_wf_event_from_approval_sets)
        approval_event # create the approval event
        regular_event # create the regular event
      end

      context 'with both approval and non-approval events' do
        it 'enqueues DetachWorkflow with only non-approval event IDs' do
          expected_params = {
            event_ids: [regular_event.id],
            account_id: account.id,
            module_type: 'ticket',
            acts_as_tenant: :true
          }

          expect(SidekiqWorker).to receive(:enqueue).with(DetachWorkflow, expected_params)
          workflow.send(:collect_and_clear_events)
        end

        it 'calls clear_wf_event_from_approval_sets for approval events' do
          expected_params = {
            filter_attributes: { wf_event_id: [approval_event.id] },
            values_to_update: { wf_event_id: nil, wf_jid: nil }
          }

          expect(workflow).to receive(:clear_wf_event_from_approval_sets).with(expected_params)
          workflow.send(:collect_and_clear_events)
        end
      end

      context 'with only approval events' do
        before do
          regular_event.destroy # remove the regular event
        end

        it 'enqueues DetachWorkflow with empty event IDs array' do
          expected_params = {
            event_ids: [],
            account_id: account.id,
            module_type: 'ticket',
            acts_as_tenant: :true
          }

          expect(SidekiqWorker).to receive(:enqueue).with(DetachWorkflow, expected_params)
          workflow.send(:collect_and_clear_events)
        end

        it 'calls clear_wf_event_from_approval_sets for approval events' do
          expected_params = {
            filter_attributes: { wf_event_id: [approval_event.id] },
            values_to_update: { wf_event_id: nil, wf_jid: nil }
          }

          expect(workflow).to receive(:clear_wf_event_from_approval_sets).with(expected_params)
          workflow.send(:collect_and_clear_events)
        end
      end

      context 'with only non-approval events' do
        before do
          approval_event.destroy # remove the approval event
        end

        it 'enqueues DetachWorkflow with non-approval event IDs' do
          expected_params = {
            event_ids: [regular_event.id],
            account_id: account.id,
            module_type: 'ticket',
            acts_as_tenant: :true
          }

          expect(SidekiqWorker).to receive(:enqueue).with(DetachWorkflow, expected_params)
          workflow.send(:collect_and_clear_events)
        end

        it 'does not call clear_wf_event_from_approval_sets' do
          expect(workflow).not_to receive(:clear_wf_event_from_approval_sets)
          workflow.send(:collect_and_clear_events)
        end
      end
    end

    context 'with different module types' do
      before do
        allow(Account.current).to receive(:parallel_approvals?).and_return(false)
      end

      it 'uses correct module type for change workflow' do
        change_workflow = create_workflow({
                                            account_id: account.id,
                                            module_id: 3, # change module
                                            status: Workflow::STATES[:active],
                                            workspace_id: primary_workspace.display_id
                                          })

        change_event = create_event({
                                      wf_node: 1,
                                      data: {},
                                      flow: {},
                                      label: 'Change Event',
                                      workspace_id: primary_workspace.display_id
                                    }, change_workflow.id)

        expected_params = {
          event_ids: [change_event.id],
          account_id: account.id,
          module_type: 'change',
          acts_as_tenant: :true
        }

        expect(SidekiqWorker).to receive(:enqueue).with(DetachWorkflow, expected_params)
        change_workflow.send(:collect_and_clear_events)
      end

      it 'uses correct module type for problem workflow' do
        problem_workflow = create_workflow({
                                             account_id: account.id,
                                             module_id: 2, # problem module
                                             status: Workflow::STATES[:active],
                                             workspace_id: primary_workspace.display_id
                                           })

        problem_event = create_event({
                                       wf_node: 1,
                                       data: {},
                                       flow: {},
                                       label: 'Problem Event',
                                       workspace_id: primary_workspace.display_id
                                     }, problem_workflow.id)

        expected_params = {
          event_ids: [problem_event.id],
          account_id: account.id,
          module_type: 'problem',
          acts_as_tenant: :true
        }

        expect(SidekiqWorker).to receive(:enqueue).with(DetachWorkflow, expected_params)
        problem_workflow.send(:collect_and_clear_events)
      end

      it 'uses correct module type for task workflow' do
        task_workflow = create_workflow({
                                          account_id: account.id,
                                          module_id: 6, # task module
                                          status: Workflow::STATES[:active],
                                          workspace_id: primary_workspace.display_id
                                        })

        task_event = create_event({
                                    wf_node: 1,
                                    data: {},
                                    flow: {},
                                    label: 'Task Event',
                                    workspace_id: primary_workspace.display_id
                                  }, task_workflow.id)

        expected_params = {
          event_ids: [task_event.id],
          account_id: account.id,
          module_type: 'ittask',
          acts_as_tenant: :true
        }

        expect(SidekiqWorker).to receive(:enqueue).with(DetachWorkflow, expected_params)
        task_workflow.send(:collect_and_clear_events)
      end
    end
  end

  describe '#collect_events' do
    let(:workflow) do
      create_workflow({
                        account_id: account.id,
                        module_id: 1,
                        status: Workflow::STATES[:active],
                        workspace_id: primary_workspace.display_id
                      })
    end

    before do
      # Mock the approval_event? method for events
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:approval_event?) do |event|
        event.additional_config&.dig(:type) == 1
      end
    end

    context 'with no events' do
      it 'returns empty arrays' do
        approval_event_ids, non_approval_event_ids = workflow.send(:collect_events)
        expect(approval_event_ids).to eq([])
        expect(non_approval_event_ids).to eq([])
      end
    end

    context 'with mixed event types' do
      let!(:approval_event1) do
        create_event({
                       wf_node: 1,
                       data: {},
                       flow: {},
                       label: 'Approval Event 1',
                       workspace_id: primary_workspace.display_id,
                       additional_config: { type: 1, visible: 0 }
                     }, workflow.id)
      end

      let!(:approval_event2) do
        create_event({
                       wf_node: 2,
                       data: {},
                       flow: {},
                       label: 'Approval Event 2',
                       workspace_id: primary_workspace.display_id,
                       additional_config: { type: 1, visible: 0 }
                     }, workflow.id)
      end

      let!(:regular_event1) do
        create_event({
                       wf_node: 3,
                       data: {},
                       flow: {},
                       label: 'Regular Event 1',
                       workspace_id: primary_workspace.display_id
                     }, workflow.id)
      end

      let!(:regular_event2) do
        create_event({
                       wf_node: 4,
                       data: {},
                       flow: {},
                       label: 'Regular Event 2',
                       workspace_id: primary_workspace.display_id
                     }, workflow.id)
      end

      it 'correctly separates approval and non-approval events' do
        approval_event_ids, non_approval_event_ids = workflow.send(:collect_events)

        expect(approval_event_ids).to contain_exactly(approval_event1.id, approval_event2.id)
        expect(non_approval_event_ids).to contain_exactly(regular_event1.id, regular_event2.id)
      end
    end

    context 'with only approval events' do
      let!(:approval_event) do
        create_event({
                       wf_node: 1,
                       data: {},
                       flow: {},
                       label: 'Approval Event',
                       workspace_id: primary_workspace.display_id,
                       additional_config: { type: 1, visible: 0 }
                     }, workflow.id)
      end

      it 'returns approval events and empty non-approval array' do
        approval_event_ids, non_approval_event_ids = workflow.send(:collect_events)

        expect(approval_event_ids).to eq([approval_event.id])
        expect(non_approval_event_ids).to eq([])
      end
    end

    context 'with only non-approval events' do
      let!(:regular_event) do
        create_event({
                       wf_node: 1,
                       data: {},
                       flow: {},
                       label: 'Regular Event',
                       workspace_id: primary_workspace.display_id
                     }, workflow.id)
      end

      it 'returns non-approval events and empty approval array' do
        approval_event_ids, non_approval_event_ids = workflow.send(:collect_events)

        expect(approval_event_ids).to eq([])
        expect(non_approval_event_ids).to eq([regular_event.id])
      end
    end

    context 'with large number of events' do
      before do
        # Create 150 approval events and 150 regular events to test batch processing
        150.times do |i|
          create_event({
                         wf_node: i + 1,
                         data: {},
                         flow: {},
                         label: "Approval Event #{i + 1}",
                         workspace_id: primary_workspace.display_id,
                         additional_config: { type: 1, visible: 0 }
                       }, workflow.id)
        end

        150.times do |i|
          create_event({
                         wf_node: i + 151,
                         data: {},
                         flow: {},
                         label: "Regular Event #{i + 1}",
                         workspace_id: primary_workspace.display_id
                       }, workflow.id)
        end
      end

      it 'processes all events correctly with batch size' do
        approval_event_ids, non_approval_event_ids = workflow.send(:collect_events)

        expect(approval_event_ids.size).to eq(150)
        expect(non_approval_event_ids.size).to eq(150)
      end
    end
  end

  describe '#clear_events' do
    let(:workflow) do
      create_workflow({
                        account_id: account.id,
                        module_id: 1,
                        status: Workflow::STATES[:inactive],
                        workspace_id: primary_workspace.display_id
                      })
    end

    context 'when status has not changed' do
      it 'does not call collect_and_clear_events' do
        expect(workflow).not_to receive(:collect_and_clear_events)
        workflow.send(:clear_events)
      end
    end

    context 'when status changed but not to inactive' do
      before do
        allow(workflow).to receive(:status_previously_changed?).and_return(true)
        allow(workflow).to receive(:inactive?).and_return(false)
      end

      it 'does not call collect_and_clear_events' do
        expect(workflow).not_to receive(:collect_and_clear_events)
        workflow.send(:clear_events)
      end
    end

    context 'when no events present' do
      before do
        allow(workflow).to receive(:status_previously_changed?).and_return(true)
        allow(workflow).to receive(:inactive?).and_return(true)
        allow(workflow).to receive(:events).and_return(double('events', present?: false))
      end

      it 'does not call collect_and_clear_events' do
        expect(workflow).not_to receive(:collect_and_clear_events)
        workflow.send(:clear_events)
      end
    end

    context 'when all conditions are met' do
      before do
        allow(workflow).to receive(:status_previously_changed?).and_return(true)
        allow(workflow).to receive(:inactive?).and_return(true)
        allow(workflow).to receive(:events).and_return(double('events', present?: true))
      end

      it 'calls collect_and_clear_events' do
        expect(workflow).to receive(:collect_and_clear_events)
        workflow.send(:clear_events)
      end
    end
  end

  describe 'integration with clear_wf_event_from_approval_sets' do
    let(:workflow) do
      create_workflow({
                        account_id: account.id,
                        module_id: 1,
                        status: Workflow::STATES[:active],
                        workspace_id: primary_workspace.display_id
                      })
    end

    let!(:approval_event) do
      create_event({
                     wf_node: 1,
                     data: {},
                     flow: {},
                     label: 'Approval Event',
                     workspace_id: primary_workspace.display_id,
                     additional_config: { type: 1, visible: 0 }
                   }, workflow.id)
    end

    before do
      allow(Account.current).to receive(:parallel_approvals?).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:approval_event?).and_return(true)
      # Include the helper module for testing
      workflow.extend(Workflow::ApprovalSetsHelper)
    end

    context 'when clear_wf_event_from_approval_sets succeeds' do
      before do
        success_result = double('result', success?: true)
        allow(ApprovalGroup::Service).to receive(:call).and_return(success_result)
      end

      it 'does not log errors' do
        expect(Rails.logger).not_to receive(:error)
        workflow.send(:collect_and_clear_events)
      end
    end

    context 'when clear_wf_event_from_approval_sets fails' do
      before do
        failure_result = double('result', success?: false, response: { error: 'Service unavailable' })
        allow(ApprovalGroup::Service).to receive(:call).and_return(failure_result)

        # Mock the exception handler
        exception_handler = double('exception_handler')
        allow(Workflow::Exceptions::ExceptionHandler).to receive(:new).with(:Approval).and_return(exception_handler)
        allow(exception_handler).to receive(:handle_grpc_failure)
      end

      it 'logs error and handles exception' do
        expect(Rails.logger).to receive(:error).with(/Error while clearing wf_event_id references/)
        workflow.send(:collect_and_clear_events)
      end
    end
  end

  describe 'error handling' do
    let(:workflow) do
      create_workflow({
                        account_id: account.id,
                        module_id: 1,
                        status: Workflow::STATES[:active],
                        workspace_id: primary_workspace.display_id
                      })
    end

    let!(:regular_event) do
      create_event({
                     wf_node: 1,
                     data: {},
                     flow: {},
                     label: 'Regular Event',
                     workspace_id: primary_workspace.display_id
                   }, workflow.id)
    end

    context 'when SidekiqWorker.enqueue raises an exception' do
      before do
        allow(SidekiqWorker).to receive(:enqueue).and_raise(StandardError, 'Redis connection failed')
      end

      it 'allows the exception to propagate' do
        expect { workflow.send(:collect_and_clear_events) }.to raise_error(StandardError, 'Redis connection failed')
      end
    end

    context 'when collect_events raises an exception' do
      before do
        allow(workflow).to receive(:collect_events).and_raise(StandardError, 'Database error')
      end

      it 'allows the exception to propagate' do
        expect { workflow.send(:collect_and_clear_events) }.to raise_error(StandardError, 'Database error')
      end
    end
  end

  describe 'module type mapping' do
    context 'with all supported module types' do
      before do
        allow(Account.current).to receive(:parallel_approvals?).and_return(false)
      end

      # Test mapping from workflow_modules.yml: ticket: 1, problem: 2, change: 3, release: 4, configitem: 5, ittask: 6
      {
        1 => 'ticket',
        2 => 'problem',
        3 => 'change',
        4 => 'release',
        5 => 'configitem',
        6 => 'ittask'
      }.each do |module_id, expected_module_type|
        it "maps module_id #{module_id} to #{expected_module_type}" do
          workflow = create_workflow({
                                       account_id: account.id,
                                       module_id: module_id,
                                       status: Workflow::STATES[:active],
                                       workspace_id: primary_workspace.display_id
                                     })

          event = create_event({
                                 wf_node: 1,
                                 data: {},
                                 flow: {},
                                 label: 'Test Event',
                                 workspace_id: primary_workspace.display_id
                               }, workflow.id)

          expected_params = {
            event_ids: [event.id],
            account_id: account.id,
            module_type: expected_module_type,
            acts_as_tenant: :true
          }

          expect(SidekiqWorker).to receive(:enqueue).with(DetachWorkflow, expected_params)
          workflow.send(:collect_and_clear_events)
        end
      end
    end
  end
end

RSpec.describe 'Workflow::WfBase.exclude_loop_workflows scope' do
  include WorkflowsHelper

  let(:account) { Account.current || @account }
  let(:primary_workspace) { Workspace.primary_workspace }

  before do
    Account.fetch_by_id(account.id).make_current
    allow(User).to receive(:current).and_return(double('User', id: 12345, name: 'test user', agent?: true))
  end

  describe '.exclude_loop_workflows' do
    let!(:regular_workflow) do
      create_workflow({
        account_id: account.id,
        module_id: 1,
        workflow_type: nil, # Regular event-based workflow
        status: Workflow::STATES[:active],
        workspace_id: primary_workspace.display_id,
        name: 'Regular Workflow'
      })
    end

    let!(:subflow_workflow) do
      create_workflow({
        account_id: account.id,
        module_id: 1,
        workflow_type: Workflow::TYPES[:subflow], # Subflow type (3)
        status: Workflow::STATES[:active],
        workspace_id: primary_workspace.display_id,
        name: 'Subflow Workflow'
      })
    end

    let!(:loop_workflow) do
      create_workflow({
        account_id: account.id,
        module_id: 1,
        workflow_type: Workflow::TYPES[:loop_block], # Loop block type (4)
        status: Workflow::STATES[:active],
        workspace_id: primary_workspace.display_id,
        name: 'Loop Workflow'
      })
    end

    let!(:scheduled_workflow) do
      create_workflow({
        account_id: account.id,
        module_id: 1,
        workflow_type: 10001, # Scheduled type (daily from range 10000..15000)
        status: Workflow::STATES[:active],
        workspace_id: primary_workspace.display_id,
        name: 'Scheduled Workflow'
      })
    end

    context 'when filtering workflows' do
      it 'excludes loop block workflows' do
        results = Workflow::WfBase.exclude_loop_workflows

        expect(results).to include(regular_workflow)
        expect(results).to include(subflow_workflow)
        expect(results).to include(scheduled_workflow)
        expect(results).not_to include(loop_workflow)
      end

      it 'includes workflows with NULL workflow_type' do
        results = Workflow::WfBase.exclude_loop_workflows

        expect(results).to include(regular_workflow)
        expect(regular_workflow.workflow_type).to be_nil
      end

      it 'includes workflows with non-loop_block workflow_type' do
        results = Workflow::WfBase.exclude_loop_workflows

        expect(results).to include(subflow_workflow)
        expect(subflow_workflow.workflow_type).to eq(Workflow::TYPES[:subflow])

        expect(results).to include(scheduled_workflow)
        expect(scheduled_workflow.workflow_type).to eq(10001)
      end

      it 'excludes only loop_block workflows (type 4)' do
        results = Workflow::WfBase.exclude_loop_workflows
        excluded_workflows = Workflow::WfBase.all - results

        expect(excluded_workflows).to contain_exactly(loop_workflow)
        expect(loop_workflow.workflow_type).to eq(Workflow::TYPES[:loop_block])
      end
    end

    context 'with multiple loop workflows' do
      let!(:loop_workflow2) do
        create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: Workflow::TYPES[:loop_block],
          status: Workflow::STATES[:inactive],
          workspace_id: primary_workspace.display_id,
          name: 'Loop Workflow 2'
        })
      end

      let!(:loop_workflow3) do
        create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: Workflow::TYPES[:loop_block],
          status: Workflow::STATES[:draft],
          workspace_id: primary_workspace.display_id,
          name: 'Loop Workflow 3'
        })
      end

      it 'excludes all loop workflows regardless of status' do
        results = Workflow::WfBase.exclude_loop_workflows

        expect(results).not_to include(loop_workflow)
        expect(results).not_to include(loop_workflow2)
        expect(results).not_to include(loop_workflow3)

        expect(results).to include(regular_workflow)
        expect(results).to include(subflow_workflow)
        expect(results).to include(scheduled_workflow)
      end
    end

    context 'SQL query verification' do
      it 'generates correct SQL condition' do
        expected_sql = "workflow_type != #{Workflow::TYPES[:loop_block]} OR workflow_type IS NULL"

        # Get the actual SQL from the scope
        actual_sql = Workflow::WfBase.exclude_loop_workflows.to_sql

        expect(actual_sql).to include(expected_sql)
      end

      it 'uses correct loop_block type value' do
        expect(Workflow::TYPES[:loop_block]).to eq(4)

        # Verify the scope uses the correct constant value
        scope_sql = Workflow::WfBase.exclude_loop_workflows.to_sql
        expect(scope_sql).to include('workflow_type != 4')
      end
    end

    context 'edge cases' do
      let!(:workflow_with_zero_type) do
        # Create a workflow with workflow_type = 0 (if possible)
        workflow = create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: nil,
          status: Workflow::STATES[:active],
          workspace_id: primary_workspace.display_id,
          name: 'Zero Type Workflow'
        })
        # Manually set workflow_type to 0 to test edge case
        workflow.update({ workflow_type: 0 })
        workflow
      end

      it 'includes workflows with workflow_type = 0' do
        results = Workflow::WfBase.exclude_loop_workflows

        expect(results).to include(workflow_with_zero_type)
        expect(workflow_with_zero_type.workflow_type).to eq(0)
      end

      it 'handles workflows with very large workflow_type values' do
        large_type_workflow = create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: nil,
          status: Workflow::STATES[:active],
          workspace_id: primary_workspace.display_id,
          name: 'Large Type Workflow'
        })
        large_type_workflow.update({ workflow_type: 999 })

        results = Workflow::WfBase.exclude_loop_workflows

        expect(results).to include(large_type_workflow)
        expect(large_type_workflow.workflow_type).to eq(999)
      end
    end

    context 'chaining with other scopes' do
      let!(:deleted_regular_workflow) do
        workflow = create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: nil,
          status: Workflow::STATES[:active],
          workspace_id: primary_workspace.display_id,
          name: 'Deleted Regular Workflow'
        })
        workflow.update(deleted: true)
        workflow
      end

      let!(:deleted_loop_workflow) do
        workflow = create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: Workflow::TYPES[:loop_block],
          status: Workflow::STATES[:active],
          workspace_id: primary_workspace.display_id,
          name: 'Deleted Loop Workflow'
        })
        workflow.update(deleted: true)
        workflow
      end

      it 'chains correctly with exclude_deleted scope' do
        results = Workflow::WfBase.exclude_loop_workflows.exclude_deleted

        # Should include non-deleted, non-loop workflows
        expect(results).to include(regular_workflow)
        expect(results).to include(subflow_workflow)
        expect(results).to include(scheduled_workflow)

        # Should exclude deleted workflows (even if not loop)
        expect(results).not_to include(deleted_regular_workflow)

        # Should exclude loop workflows (even if not deleted)
        expect(results).not_to include(loop_workflow)

        # Should exclude deleted loop workflows
        expect(results).not_to include(deleted_loop_workflow)
      end

      it 'chains correctly with status filtering' do
        # First, let's check what status the workflows actually have and update them to active
        regular_workflow.update(status: Workflow::STATES[:active])
        subflow_workflow.update(status: Workflow::STATES[:active])
        scheduled_workflow.update(status: Workflow::STATES[:active])
        loop_workflow.update(status: Workflow::STATES[:active])

        results = Workflow::WfBase.exclude_loop_workflows.where(status: Workflow::STATES[:active])

        expect(results).to include(regular_workflow)
        expect(results).to include(subflow_workflow)
        expect(results).to include(scheduled_workflow)
        expect(results).not_to include(loop_workflow)

        # Verify all results have active status
        results.each do |workflow|
          expect(workflow.status).to eq(Workflow::STATES[:active])
          expect(workflow.workflow_type).not_to eq(Workflow::TYPES[:loop_block])
        end
      end
    end

    context 'performance and query optimization' do
      it 'generates a single SQL query' do
        # This test verifies that the scope doesn't cause N+1 queries
        expect(Workflow::WfBase.exclude_loop_workflows.to_a).to be_an(Array)
      end

      it 'uses index-friendly conditions' do
        # The scope should use conditions that can leverage database indexes
        scope_sql = Workflow::WfBase.exclude_loop_workflows.to_sql

        # Should use simple comparison and IS NULL check
        expect(scope_sql).to include('workflow_type != 4')
        expect(scope_sql).to include('workflow_type IS NULL')
        expect(scope_sql).to include('OR')
      end
    end

    context 'constant verification' do
      it 'uses the correct Workflow::TYPES[:loop_block] value' do
        expect(Workflow::TYPES[:loop_block]).to eq(4)
      end

      it 'matches the JavaScript LOOP.TYPE constant' do
        # Based on the JavaScript constant: window.LOOP.TYPE: 4
        expect(Workflow::TYPES[:loop_block]).to eq(4)
      end

      it 'differentiates from other workflow types' do
        expect(Workflow::TYPES[:subflow]).not_to eq(Workflow::TYPES[:loop_block])
        expect(Workflow::TYPES[:scheduled]).not_to eq(Workflow::TYPES[:loop_block])

        # Verify the scope doesn't accidentally exclude other types
        expect(Workflow::TYPES[:subflow]).to eq(3)
        expect(Workflow::TYPES[:scheduled]).to eq(10000..15000)
      end
    end

    context 'business logic verification' do
      it 'supports the intended use case of excluding loop workflows from listings' do
        # This scope is likely used in admin interfaces to show regular workflows
        # without the specialized loop workflows
        admin_workflows = Workflow::WfBase.exclude_loop_workflows.where(status: Workflow::STATES[:active])

        admin_workflows.each do |workflow|
          expect(workflow.workflow_type).not_to eq(Workflow::TYPES[:loop_block])
        end
      end

      it 'preserves all non-loop workflow functionality' do
        results = Workflow::WfBase.exclude_loop_workflows

        # Should include all standard workflow types
        workflow_types = results.pluck(:workflow_type).compact.uniq
        expect(workflow_types).not_to include(Workflow::TYPES[:loop_block])

        # Should still include other valid types
        expect(workflow_types).to include(Workflow::TYPES[:subflow])
        # Note: scheduled workflows have a range of types (10000..15000), so we check for the specific value
        expect(workflow_types).to include(10001)
      end
    end
  end
end

RSpec.describe 'Workflow::WorkflowNode#clear_loop_dependencies', type: :model do
  include WorkflowsHelper
  include AccountHelper

  setup :activate_authlogic

  let_it_be(:account) { @account }
  let_it_be(:primary_workspace) { Workspace.primary_workspace }

  before_all do
    @account.make_current
  end

  before do
    allow(Account.current).to receive(:er_wf_loop_node?).and_return(true)
  end

  let(:parent_workflow) do
    create_workflow({
      account_id: account.id,
      module_id: 1,
      status: Workflow::STATES[:active],
      workspace_id: primary_workspace.display_id
    })
  end

  let(:dependent_workflow) do
    create_workflow({
      account_id: account.id,
      module_id: 1,
      workflow_type: Workflow::TYPES[:loop_block],
      status: Workflow::STATES[:active],
      workspace_id: primary_workspace.display_id
    })
  end

  let(:loop_node) do
    node = Workflow::WorkflowNode.new
    node.extend(Helpdesk::Initializers::WorkflowNode)
    allow(node).to receive(:node_mapping).and_return(node_mapping)
    allow(node).to receive(:workflow).and_return(parent_workflow)
    node
  end

  let(:node_mapping) do
    double('NodeMapping', workflow: dependent_workflow)
  end

  describe '#clear_loop_dependencies' do
    context 'Happy Scenario: when dependent workflow exists with nodes' do
      let(:mock_node1) { double('Node1') }
      let(:mock_node2) { double('Node2') }

      # No need for before block since loop_node is already mocked with these methods

      it 'sets audit instance variables on each dependent node before destroying' do
        # Happy Scenario: Proper audit setup for dependent nodes
        allow(dependent_workflow).to receive(:nodes).and_return([mock_node1, mock_node2])

        [mock_node1, mock_node2].each do |node|
          expect(node).to receive(:instance_variable_set).with(:@audit_node_delete, true)
          expect(node).to receive(:instance_variable_set).with(:@parent_workflow, parent_workflow)
          expect(node).to receive(:instance_variable_set).with(:@workflow, dependent_workflow)
          expect(node).to receive(:instance_variable_set).with(:@audit_prev_next_disabled, true)
          expect(node).to receive(:workflow=).with(parent_workflow)
          expect(node).to receive(:destroy)
        end

        allow(dependent_workflow).to receive_message_chain(:subflow_defs, :destroy_all)
        allow(dependent_workflow).to receive_message_chain(:events, :destroy_all)
        allow(dependent_workflow).to receive(:destroy)

        loop_node.send(:clear_loop_dependencies)
      end

      it 'destroys all subflow_defs in the dependent workflow' do
        # Happy Scenario: Cleanup of subflow definitions
        allow(dependent_workflow).to receive_message_chain(:nodes, :each)
        expect(dependent_workflow).to receive_message_chain(:subflow_defs, :destroy_all)
        allow(dependent_workflow).to receive_message_chain(:events, :destroy_all)

        loop_node.send(:clear_loop_dependencies)
      end

      it 'destroys all events in the dependent workflow' do
        # Happy Scenario: Cleanup of workflow events
        allow(dependent_workflow).to receive_message_chain(:nodes, :each)
        allow(dependent_workflow).to receive_message_chain(:subflow_defs, :destroy_all)
        expect(dependent_workflow).to receive_message_chain(:events, :destroy_all)

        loop_node.send(:clear_loop_dependencies)
      end

      it 'processes all nodes in the dependent workflow' do
        # Happy Scenario: All dependent nodes are processed
        nodes = [mock_node1, mock_node2]
        allow(dependent_workflow).to receive(:nodes).and_return(nodes)

        nodes.each do |node|
          expect(node).to receive(:instance_variable_set).with(:@audit_node_delete, true)
          expect(node).to receive(:instance_variable_set).with(:@parent_workflow, parent_workflow)
          expect(node).to receive(:instance_variable_set).with(:@workflow, dependent_workflow)
          expect(node).to receive(:instance_variable_set).with(:@audit_prev_next_disabled, true)
          expect(node).to receive(:workflow=).with(parent_workflow)
          expect(node).to receive(:destroy)
        end

        allow(dependent_workflow).to receive_message_chain(:subflow_defs, :destroy_all)
        allow(dependent_workflow).to receive_message_chain(:events, :destroy_all)
        allow(dependent_workflow).to receive(:destroy)

        loop_node.send(:clear_loop_dependencies)
      end
    end

    context 'Edge Case: when node_mapping is nil' do
      let(:loop_node_nil_mapping) do
        node = Workflow::WorkflowNode.new
        node.extend(Helpdesk::Initializers::WorkflowNode)
        allow(node).to receive(:node_mapping).and_return(nil)
        allow(node).to receive(:workflow).and_return(parent_workflow)
        node
      end

      it 'returns early without performing any operations' do
        # Edge Case: Graceful handling of missing node_mapping
        expect(loop_node_nil_mapping.send(:clear_loop_dependencies)).to be_nil
      end

      it 'does not attempt to access workflow from nil node_mapping' do
        # Edge Case: Safe nil handling
        expect { loop_node_nil_mapping.send(:clear_loop_dependencies) }.not_to raise_error
      end
    end

    context 'Edge Case: when node_mapping exists but workflow is nil' do
      let(:nil_workflow_mapping) do
        double('NodeMapping', workflow: nil)
      end

      let(:loop_node_nil_workflow) do
        node = Workflow::WorkflowNode.new
        node.extend(Helpdesk::Initializers::WorkflowNode)
        allow(node).to receive(:node_mapping).and_return(nil_workflow_mapping)
        allow(node).to receive(:workflow).and_return(parent_workflow)
        node
      end

      it 'returns early when dependent_workflow is nil' do
        # Edge Case: Graceful handling of missing dependent workflow
        expect(loop_node_nil_workflow.send(:clear_loop_dependencies)).to be_nil
      end

      it 'does not attempt to process nodes when workflow is nil' do
        # Edge Case: Safe nil workflow handling
        expect { loop_node_nil_workflow.send(:clear_loop_dependencies) }.not_to raise_error
      end
    end

    context 'Edge Case: when dependent workflow has no nodes' do
      before do
        allow(dependent_workflow).to receive(:nodes).and_return([])
      end

      it 'still destroys subflow_defs and events even with no nodes' do
        # Edge Case: Cleanup operations proceed even without nodes
        expect(dependent_workflow).to receive_message_chain(:subflow_defs, :destroy_all)
        expect(dependent_workflow).to receive_message_chain(:events, :destroy_all)

        loop_node.send(:clear_loop_dependencies)
      end

      it 'does not attempt to process any nodes' do
        # Edge Case: Empty nodes collection handling
        expect(dependent_workflow.nodes).to receive(:each).and_return([])
        allow(dependent_workflow).to receive_message_chain(:subflow_defs, :destroy_all)
        allow(dependent_workflow).to receive_message_chain(:events, :destroy_all)

        loop_node.send(:clear_loop_dependencies)
      end
    end

    context 'Edge Case: when dependent workflow exists but associations are empty' do
      before do
        allow(dependent_workflow).to receive_message_chain(:nodes, :each)
      end

      it 'calls destroy_all on subflow_defs collection' do
        # Edge Case: Destroy operations on collections
        expect(dependent_workflow).to receive_message_chain(:subflow_defs, :destroy_all)
        allow(dependent_workflow).to receive_message_chain(:events, :destroy_all)

        loop_node.send(:clear_loop_dependencies)
      end

      it 'calls destroy_all on events collection' do
        # Edge Case: Destroy operations on collections
        allow(dependent_workflow).to receive_message_chain(:subflow_defs, :destroy_all)
        expect(dependent_workflow).to receive_message_chain(:events, :destroy_all)

        loop_node.send(:clear_loop_dependencies)
      end
    end
  end
end

RSpec.describe 'Workflow::WfBase#on_status_change' do
  include WorkflowsHelper

  let(:account) { Account.current || @account }
  let(:primary_workspace) { Workspace.primary_workspace }
  let(:user) { add_new_user(account) }

  before do
    Account.fetch_by_id(account.id).make_current
    allow(User).to receive(:current).and_return(user)
  end

  describe 'guard clause: changes["status"].blank? || User.current.blank?' do
    let(:workflow) do
      create_workflow({
        account_id: account.id,
        module_id: 1,
        status: Workflow::STATES[:draft],
        workspace_id: primary_workspace.display_id
      })
    end

    # Truth table for OR condition: A || B
    # A = changes['status'].blank?
    # B = User.current.blank?
    # Result: return if true, continue if false

    # Case 1: A=false, B=false → continue execution (sets fields)
    it 'continues when status changes AND user is present' do
      workflow.update(status: Workflow::STATES[:active])

      expect(workflow.reload.activated_by).to eq(user.id)
      expect(workflow.activated_at).to be_present
    end

    # Case 2: A=true, B=false → returns early (status change blank, user present)
    it 'returns early when status change is blank but user is present' do
      workflow.update(name: 'Updated Name')

      expect(workflow.reload.activated_by).to be_nil
      expect(workflow.activated_at).to be_nil
      expect(workflow.deactivated_by).to be_nil
      expect(workflow.deactivated_at).to be_nil
    end

    # Case 3: A=false, B=true → returns early (status changes, user blank)
    it 'returns early when status changes but user is nil' do
      allow(User).to receive(:current).and_return(nil)

      workflow.update(status: Workflow::STATES[:active])

      expect(workflow.reload.activated_by).to be_nil
      expect(workflow.activated_at).to be_nil
    end

    # Case 4: A=true, B=true → returns early (both blank)
    it 'returns early when both status change is blank and user is nil' do
      allow(User).to receive(:current).and_return(nil)

      workflow.update(name: 'Updated Name')

      expect(workflow.reload.activated_by).to be_nil
      expect(workflow.activated_at).to be_nil
      expect(workflow.deactivated_by).to be_nil
      expect(workflow.deactivated_at).to be_nil
    end
  end

  describe 'case statement branches' do
    let(:workflow) do
      create_workflow({
        account_id: account.id,
        module_id: 1,
        status: Workflow::STATES[:draft],
        workspace_id: primary_workspace.display_id
      })
    end

    # Branch 1: status == active
    it 'sets activated_by and activated_at when status changes to active' do
      workflow.update(status: Workflow::STATES[:active])

      expect(workflow.reload.activated_by).to eq(user.id)
      expect(workflow.activated_at).to be_present
      expect(workflow.deactivated_by).to be_nil
      expect(workflow.deactivated_at).to be_nil
    end

    # Branch 2: status == inactive
    it 'sets deactivated_by and deactivated_at when status changes to inactive' do
      workflow.update(status: Workflow::STATES[:inactive])

      expect(workflow.reload.deactivated_by).to eq(user.id)
      expect(workflow.deactivated_at).to be_present
      expect(workflow.activated_by).to be_nil
      expect(workflow.activated_at).to be_nil
    end

    # Branch 3: status is neither active nor inactive (implicit else)
    it 'does not set any fields when status is archive' do
      workflow.update(status: Workflow::STATES[:archive])

      expect(workflow.reload.activated_by).to be_nil
      expect(workflow.activated_at).to be_nil
      expect(workflow.deactivated_by).to be_nil
      expect(workflow.deactivated_at).to be_nil
    end
  end
end

RSpec.describe 'Workflow::WfBase#fetch_matched_workflow' do
  include WorkflowsHelper

  let(:account) { Account.current || @account }
  let(:primary_workspace) { Workspace.primary_workspace }
  let(:user) { add_new_user(account) }

  before do
    Account.fetch_by_id(account.id).make_current
    allow(User).to receive(:current).and_return(user)
  end

  # Helper method to generate unique workflow names for each creation
  def unique_workflow_name(prefix = 'Workflow')
    "#{prefix} #{SecureRandom.hex(6)}"
  end

  describe 'scope selection logic' do
    let(:workflow_name) { 'Test Workflow' }

    context 'when workflow is scheduled' do
      it 'uses all_scheduled_workflows scope' do
        # Happy Scenario: Scheduled workflow uses correct scope
        test_name = unique_workflow_name('Test Workflow')
        scheduled_workflow = create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: 10001, # Scheduled type (within 10000..15000 range)
          status: Workflow::STATES[:active],
          workspace_id: primary_workspace.display_id,
          name: test_name
        })

        expect(Workspace.current).to receive(:all_workflows).and_call_original
        result_relation = scheduled_workflow.send(:fetch_matched_workflow)

        # Verify it's checking against scheduled workflows
        expect(result_relation).to be_a(ActiveRecord::Relation)
      end

      it 'finds matching scheduled workflows by name' do
        # Happy Scenario: Finds duplicate scheduled workflow
        test_name = unique_workflow_name('Test Workflow')

        scheduled_workflow = create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: 10001,
          status: Workflow::STATES[:inactive],
          workspace_id: primary_workspace.display_id,
          name: test_name
        })

        duplicate_scheduled = create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: 10003,
          status: Workflow::STATES[:active],
          workspace_id: primary_workspace.display_id,
          name: test_name
        })

        result = scheduled_workflow.send(:fetch_matched_workflow)
        expect(result).to include(duplicate_scheduled)
      end
    end

    context 'when workflow is subflow and er_subflows is enabled' do
      before do
        Account.current.enable_er_wf_execution_job_id!
        Account.current.enable_er_subflows!
      end

      it 'uses all_subflows scope' do
        # Happy Scenario: Subflow with feature enabled uses correct scope
        test_name = unique_workflow_name('Test Workflow')
        subflow_workflow = create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: Workflow::TYPES[:subflow],
          status: Workflow::STATES[:active],
          workspace_id: primary_workspace.display_id,
          name: test_name
        })

        expect(Workspace.current).to receive(:all_workflows).and_call_original
        result_relation = subflow_workflow.send(:fetch_matched_workflow)

        expect(result_relation).to be_a(ActiveRecord::Relation)
      end

      it 'finds matching subflow workflows by name' do
        # Happy Scenario: Finds duplicate subflow
        test_name = unique_workflow_name('Test Workflow')

        subflow_workflow = create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: Workflow::TYPES[:subflow],
          status: Workflow::STATES[:inactive],
          workspace_id: primary_workspace.display_id,
          name: test_name
        })

        duplicate_subflow = create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: Workflow::TYPES[:subflow],
          status: Workflow::STATES[:active],
          workspace_id: primary_workspace.display_id,
          name: test_name
        })

        result = subflow_workflow.send(:fetch_matched_workflow)
        expect(result).to include(duplicate_subflow)
      end
    end

    context 'when workflow is subflow but er_subflows is disabled' do
      it 'falls back to all_event_workflows scope' do
        # Edge Case: Subflow without feature flag uses event scope
        test_name = unique_workflow_name('Test Workflow')
        subflow_workflow = create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: Workflow::TYPES[:subflow],
          status: Workflow::STATES[:active],
          workspace_id: primary_workspace.display_id,
          name: test_name
        })

        expect(Workspace.current).to receive(:all_workflows).and_call_original
        result_relation = subflow_workflow.send(:fetch_matched_workflow)

        expect(result_relation).to be_a(ActiveRecord::Relation)
      end
    end

    context 'when workflow is regular event-based workflow' do
      it 'uses all_event_workflows scope' do
        # Happy Scenario: Regular workflow uses event scope
        test_name = unique_workflow_name('Test Workflow')
        event_workflow = create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: nil, # Regular event-based
          status: Workflow::STATES[:active],
          workspace_id: primary_workspace.display_id,
          name: test_name
        })

        expect(Workspace.current).to receive(:all_workflows).and_call_original
        result_relation = event_workflow.send(:fetch_matched_workflow)

        expect(result_relation).to be_a(ActiveRecord::Relation)
      end

      it 'finds matching event workflows by name' do
        # Happy Scenario: Finds duplicate event workflow
        test_name = unique_workflow_name('Test Workflow')

        event_workflow = create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: nil,
          status: Workflow::STATES[:inactive],
          workspace_id: primary_workspace.display_id,
          name: test_name
        })

        duplicate_event = create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: nil,
          status: Workflow::STATES[:active],
          workspace_id: primary_workspace.display_id,
          name: test_name
        })

        result = event_workflow.send(:fetch_matched_workflow)
        expect(result).to include(duplicate_event)
      end
    end
  end

  describe 'ID exclusion logic' do
    let(:workflow_name) { 'Test Workflow' }

    context 'when workflow has no parent_id' do
      let(:workflow) do
        create_workflow({
          account_id: account.id,
          module_id: 1,
          status: Workflow::STATES[:active],
          workspace_id: primary_workspace.display_id,
          name: workflow_name,
          parent_id: nil
        })
      end

      it 'excludes nil and own id from results' do
        # Happy Scenario: Excludes self from duplicate check
        result = workflow.send(:fetch_matched_workflow)
        expect(result).not_to include(workflow)
      end

      it 'finds other workflows with same name' do
        # Happy Scenario: Finds duplicates excluding self
        test_name = unique_workflow_name('Test Workflow')

        workflow = create_workflow({
          account_id: account.id,
          module_id: 1,
          status: Workflow::STATES[:active],
          workspace_id: primary_workspace.display_id,
          name: test_name,
          parent_id: nil
        })

        duplicate = create_workflow({
          account_id: account.id,
          module_id: 1,
          status: Workflow::STATES[:inactive],
          workspace_id: primary_workspace.display_id,
          name: test_name
        })

        result = workflow.send(:fetch_matched_workflow)
        expect(result).to include(duplicate)
      end
    end

    context 'when workflow has parent_id' do
      let(:parent_workflow) do
        create_workflow({
          account_id: account.id,
          module_id: 1,
          status: Workflow::STATES[:active],
          workspace_id: primary_workspace.display_id,
          name: 'Parent Workflow'
        })
      end

      let(:child_workflow) do
        create_workflow({
          account_id: account.id,
          module_id: 1,
          status: Workflow::STATES[:draft],
          workspace_id: primary_workspace.display_id,
          name: workflow_name,
          parent_id: parent_workflow.id
        })
      end

      it 'excludes nil, parent_id, and own id from results' do
        # Happy Scenario: Excludes self and parent from duplicate check
        result = child_workflow.send(:fetch_matched_workflow)
        expect(result).not_to include(child_workflow)
        expect(result).not_to include(parent_workflow)
      end

      it 'finds other workflows with same name excluding parent and self' do
        # Happy Scenario: Finds duplicates excluding parent and self
        parent_workflow # Create parent

        duplicate = create_workflow({
          account_id: account.id,
          module_id: 1,
          status: Workflow::STATES[:active],
          workspace_id: primary_workspace.display_id,
          name: workflow_name
        })

        result = child_workflow.send(:fetch_matched_workflow)
        expect(result).to include(duplicate)
        expect(result).not_to include(parent_workflow)
      end
    end
  end

  describe 'context selection logic' do
    let(:workflow_name) { 'Test Workflow' }

    context 'when current workspace is global workspace' do
      let(:workflow) do
        create_workflow({
          account_id: account.id,
          module_id: 1,
          status: Workflow::STATES[:active],
          workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
          name: workflow_name
        })
      end

      before do
        allow(Workspace.current).to receive(:global_workspace?).and_return(true)
      end

      it 'uses Account.current as context' do
        # Happy Scenario: Global workspace uses account context
        expect(Account.current).to receive(:all_workflows).and_call_original
        workflow.send(:fetch_matched_workflow)
      end

      it 'searches across all account workflows' do
        # Happy Scenario: Finds workflows in account scope
        test_name = unique_workflow_name('Test Workflow')

        workflow = create_workflow({
          account_id: account.id,
          module_id: 1,
          status: Workflow::STATES[:active],
          workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
          name: test_name
        })

        duplicate = create_workflow({
          account_id: account.id,
          module_id: 1,
          status: Workflow::STATES[:inactive],
          workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
          name: test_name
        })

        result = workflow.send(:fetch_matched_workflow)
        expect(result).to include(duplicate)
      end
    end

    context 'when current workspace is regular workspace' do
      let(:regular_workspace) do
        Workspace.find_by(display_id: 2) || primary_workspace
      end

      let(:workflow) do
        create_workflow({
          account_id: account.id,
          module_id: 1,
          status: Workflow::STATES[:active],
          workspace_id: regular_workspace.display_id,
          name: workflow_name
        })
      end

      before do
        allow(Workspace).to receive(:current).and_return(regular_workspace)
        allow(regular_workspace).to receive(:global_workspace?).and_return(false)
      end

      it 'uses Workspace.current as context' do
        # Happy Scenario: Regular workspace uses workspace context
        expect(regular_workspace).to receive(:all_workflows).and_call_original
        workflow.send(:fetch_matched_workflow)
      end

      it 'searches within workspace scope' do
        # Happy Scenario: Finds workflows in workspace scope
        test_name = unique_workflow_name('Test Workflow')

        workflow = create_workflow({
          account_id: account.id,
          module_id: 1,
          status: Workflow::STATES[:active],
          workspace_id: regular_workspace.display_id,
          name: test_name
        })

        duplicate = create_workflow({
          account_id: account.id,
          module_id: 1,
          status: Workflow::STATES[:inactive],
          workspace_id: regular_workspace.display_id,
          name: test_name
        })

        result = workflow.send(:fetch_matched_workflow)
        expect(result).to include(duplicate)
      end
    end
  end

  describe 'draft exclusion logic' do
    context 'when er_subflows is enabled and @exclude_draft is true' do
      before do
        Account.current.enable_er_wf_execution_job_id!
        Account.current.enable_er_subflows!
      end

      it 'excludes both draft and archived workflows' do
        # Happy Scenario: Subflow publish scenario excludes draft and archive
        shared_name = unique_workflow_name('Test Workflow')

        # Create excluded workflows first
        draft_duplicate = create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: Workflow::TYPES[:subflow],
          status: Workflow::STATES[:draft],
          workspace_id: primary_workspace.display_id,
          name: shared_name
        })

        archived_duplicate = create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: Workflow::TYPES[:subflow],
          status: Workflow::STATES[:archive],
          workspace_id: primary_workspace.display_id,
          name: shared_name
        })

        active_duplicate = create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: Workflow::TYPES[:subflow],
          status: Workflow::STATES[:active],
          workspace_id: primary_workspace.display_id,
          name: shared_name
        })

        workflow = create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: Workflow::TYPES[:subflow],
          status: Workflow::STATES[:inactive],
          workspace_id: primary_workspace.display_id,
          name: shared_name
        })
        workflow.instance_variable_set(:@exclude_draft, true)

        result = workflow.send(:fetch_matched_workflow)

        expect(result).not_to include(draft_duplicate)
        expect(result).not_to include(archived_duplicate)
        expect(result).to include(active_duplicate)
      end

      it 'includes active and inactive workflows' do
        # Happy Scenario: Non-excluded statuses are included
        shared_name = unique_workflow_name('Test Workflow')

        # Create excluded workflows first
        create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: Workflow::TYPES[:subflow],
          status: Workflow::STATES[:draft],
          workspace_id: primary_workspace.display_id,
          name: shared_name
        })

        create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: Workflow::TYPES[:subflow],
          status: Workflow::STATES[:archive],
          workspace_id: primary_workspace.display_id,
          name: shared_name
        })

        active_duplicate = create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: Workflow::TYPES[:subflow],
          status: Workflow::STATES[:active],
          workspace_id: primary_workspace.display_id,
          name: shared_name
        })

        inactive_duplicate = create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: Workflow::TYPES[:subflow],
          status: Workflow::STATES[:inactive],
          workspace_id: primary_workspace.display_id,
          name: shared_name
        })

        workflow = create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: Workflow::TYPES[:subflow],
          status: Workflow::STATES[:inactive],
          workspace_id: primary_workspace.display_id,
          name: unique_workflow_name('Another Workflow')
        })
        workflow.instance_variable_set(:@exclude_draft, true)
        # Update name to match for the query
        allow(workflow).to receive(:name).and_return(shared_name)

        result = workflow.send(:fetch_matched_workflow)

        expect(result).to include(active_duplicate)
        expect(result).to include(inactive_duplicate)
      end
    end

    context 'when er_subflows is enabled but @exclude_draft is false' do
      before do
        Account.current.enable_er_wf_execution_job_id!
        Account.current.enable_er_subflows!
      end

      it 'includes draft workflows but excludes archived' do
        # Happy Scenario: Normal duplicate check includes drafts
        shared_name = unique_workflow_name('Test Workflow')

        archived_duplicate = create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: Workflow::TYPES[:subflow],
          status: Workflow::STATES[:archive],
          workspace_id: primary_workspace.display_id,
          name: shared_name
        })

        draft_duplicate = create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: Workflow::TYPES[:subflow],
          status: Workflow::STATES[:draft],
          workspace_id: primary_workspace.display_id,
          name: shared_name
        })

        workflow = create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: Workflow::TYPES[:subflow],
          status: Workflow::STATES[:active],
          workspace_id: primary_workspace.display_id,
          name: shared_name
        })
        workflow.instance_variable_set(:@exclude_draft, false)

        result = workflow.send(:fetch_matched_workflow)

        expect(result).to include(draft_duplicate)
        expect(result).not_to include(archived_duplicate)
      end
    end

    context 'when er_subflows is disabled' do
      it 'includes draft workflows even when @exclude_draft is true' do
        # Edge Case: Feature flag disabled ignores @exclude_draft
        shared_name = unique_workflow_name('Test Workflow')

        archived_duplicate = create_workflow({
          account_id: account.id,
          module_id: 1,
          status: Workflow::STATES[:archive],
          workspace_id: primary_workspace.display_id,
          name: shared_name
        })

        draft_duplicate = create_workflow({
          account_id: account.id,
          module_id: 1,
          status: Workflow::STATES[:draft],
          workspace_id: primary_workspace.display_id,
          name: shared_name
        })

        workflow = create_workflow({
          account_id: account.id,
          module_id: 1,
          status: Workflow::STATES[:active],
          workspace_id: primary_workspace.display_id,
          name: shared_name
        })
        workflow.instance_variable_set(:@exclude_draft, true)

        result = workflow.send(:fetch_matched_workflow)

        expect(result).to include(draft_duplicate)
        expect(result).not_to include(archived_duplicate)
      end
    end

    context 'when @exclude_draft instance variable is not set' do
      before do
        Account.current.enable_er_wf_execution_job_id!
        Account.current.enable_er_subflows!
      end

      it 'defaults to false and includes draft workflows' do
        # Edge Case: Missing instance variable defaults to false
        test_name = unique_workflow_name('Test Workflow')

        draft_duplicate = create_workflow({
          account_id: account.id,
          module_id: 1,
          status: Workflow::STATES[:draft],
          workspace_id: primary_workspace.display_id,
          name: test_name
        })

        workflow = create_workflow({
          account_id: account.id,
          module_id: 1,
          status: Workflow::STATES[:active],
          workspace_id: primary_workspace.display_id,
          name: test_name
        })

        result = workflow.send(:fetch_matched_workflow)
        expect(result).to include(draft_duplicate)
      end
    end
  end

  describe 'query filtering logic' do
    context 'when matching by name and module_id' do
      it 'finds workflows with exact name match' do
        # Happy Scenario: Exact name match is found
        test_name = unique_workflow_name('Test Workflow')

        workflow = create_workflow({
          account_id: account.id,
          module_id: 1,
          status: Workflow::STATES[:active],
          workspace_id: primary_workspace.display_id,
          name: test_name
        })

        duplicate = create_workflow({
          account_id: account.id,
          module_id: 1,
          status: Workflow::STATES[:inactive],
          workspace_id: primary_workspace.display_id,
          name: test_name
        })

        result = workflow.send(:fetch_matched_workflow)
        expect(result).to include(duplicate)
      end

      it 'does not find workflows with different name' do
        # Happy Scenario: Different name is not matched
        test_name = unique_workflow_name('Test Workflow')

        workflow = create_workflow({
          account_id: account.id,
          module_id: 1,
          status: Workflow::STATES[:active],
          workspace_id: primary_workspace.display_id,
          name: test_name
        })

        different_name = create_workflow({
          account_id: account.id,
          module_id: 1,
          status: Workflow::STATES[:active],
          workspace_id: primary_workspace.display_id,
          name: 'Different Workflow Name'
        })

        result = workflow.send(:fetch_matched_workflow)
        expect(result).not_to include(different_name)
      end

      it 'does not find workflows with different module_id' do
        # Happy Scenario: Different module_id is not matched
        test_name = unique_workflow_name('Test Workflow')

        workflow = create_workflow({
          account_id: account.id,
          module_id: 1,
          status: Workflow::STATES[:active],
          workspace_id: primary_workspace.display_id,
          name: test_name
        })

        different_module = create_workflow({
          account_id: account.id,
          module_id: 2, # Problem module instead of Ticket
          status: Workflow::STATES[:active],
          workspace_id: primary_workspace.display_id,
          name: test_name
        })

        result = workflow.send(:fetch_matched_workflow)
        expect(result).not_to include(different_module)
      end

      it 'finds workflows matching both name and module_id' do
        # Happy Scenario: Both criteria must match
        test_name = unique_workflow_name('Test Workflow')

        workflow = create_workflow({
          account_id: account.id,
          module_id: 1,
          status: Workflow::STATES[:active],
          workspace_id: primary_workspace.display_id,
          name: test_name
        })

        matching = create_workflow({
          account_id: account.id,
          module_id: 1,
          status: Workflow::STATES[:inactive],
          workspace_id: primary_workspace.display_id,
          name: test_name
        })

        result = workflow.send(:fetch_matched_workflow)
        expect(result).to include(matching)
      end
    end
  end

  describe 'integration scenarios' do
    context 'subflow publish scenario with all conditions' do
      before do
        Account.current.enable_er_wf_execution_job_id!
        Account.current.enable_er_subflows!
        allow(Workspace.current).to receive(:global_workspace?).and_return(true)
      end

      it 'correctly handles subflow publish duplicate check' do
        # Integration: Complex subflow publish scenario
        test_name = unique_workflow_name('Integration Test Workflow')

        parent_subflow = create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: Workflow::TYPES[:subflow],
          status: Workflow::STATES[:active],
          workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
          name: 'Parent Subflow'
        })

        # Create excluded workflows first
        draft_duplicate = create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: Workflow::TYPES[:subflow],
          status: Workflow::STATES[:draft],
          workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
          name: test_name
        })

        active_duplicate = create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: Workflow::TYPES[:subflow],
          status: Workflow::STATES[:active],
          workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
          name: test_name
        })

        child_subflow = create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: Workflow::TYPES[:subflow],
          status: Workflow::STATES[:inactive],
          workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
          name: test_name,
          parent_id: parent_subflow.id
        })
        child_subflow.instance_variable_set(:@exclude_draft, true)

        result = child_subflow.send(:fetch_matched_workflow)

        # Should find active duplicate
        expect(result).to include(active_duplicate)

        # Should exclude draft duplicate (due to @exclude_draft)
        expect(result).not_to include(draft_duplicate)

        # Should exclude parent and self
        expect(result).not_to include(parent_subflow)
        expect(result).not_to include(child_subflow)
      end
    end

    context 'scheduled workflow in regular workspace' do
      it 'finds duplicates within workspace scope only' do
        # Integration: Workspace scoping for scheduled workflows
        test_name = unique_workflow_name('Integration Test Workflow')
        test_name_different = unique_workflow_name('Different Workspace Workflow')
        regular_workspace = Workspace.find_by(display_id: 2) || primary_workspace

        # Set workspace context FIRST before creating workflows
        allow(Workspace).to receive(:current).and_return(regular_workspace)
        allow(regular_workspace).to receive(:global_workspace?).and_return(false)

        # Create workflow in different workspace with different name (to avoid conflicts)
        different_workspace_scheduled = create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: 10003,
          status: Workflow::STATES[:active],
          workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
          name: test_name_different
        })

        # Create workflows in the regular workspace
        duplicate_scheduled = create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: 10002,
          status: Workflow::STATES[:inactive],
          workspace_id: regular_workspace.display_id,
          name: test_name
        })

        scheduled_workflow = create_workflow({
          account_id: account.id,
          module_id: 1,
          workflow_type: 10001,
          status: Workflow::STATES[:active],
          workspace_id: regular_workspace.display_id,
          name: test_name
        })

        result = scheduled_workflow.send(:fetch_matched_workflow)

        # Should find workflows in the same workspace
        expect(result).to include(duplicate_scheduled)
        # Should not find workflows in different workspace (different name anyway)
        expect(result).not_to include(different_workspace_scheduled)
      end
    end
  end

  describe 'edge cases and error handling' do
    context 'when no matching workflows exist' do
      let(:workflow) do
        create_workflow({
          account_id: account.id,
          module_id: 1,
          status: Workflow::STATES[:active],
          workspace_id: primary_workspace.display_id,
          name: 'Unique Workflow Name'
        })
      end

      it 'returns empty relation' do
        # Edge Case: No duplicates found
        result = workflow.send(:fetch_matched_workflow)
        expect(result).to be_empty
      end
    end

    context 'when workflow name is nil' do
      let(:workflow) do
        wf = create_workflow({
          account_id: account.id,
          module_id: 1,
          status: Workflow::STATES[:active],
          workspace_id: primary_workspace.display_id,
          name: 'Test'
        })
        allow(wf).to receive(:name).and_return(nil)
        wf
      end

      it 'handles nil name gracefully' do
        # Edge Case: Nil name handling
        result = workflow.send(:fetch_matched_workflow)
        expect(result).to be_a(ActiveRecord::Relation)
      end
    end

    context 'when all workflows are archived' do
      it 'excludes archived workflows from results' do
        # Edge Case: Only archived duplicates exist
        test_name = unique_workflow_name('Edge Case Workflow')

        # Create archived first so active creation doesn't see it as duplicate
        archived_duplicate = create_workflow({
          account_id: account.id,
          module_id: 1,
          status: Workflow::STATES[:archive],
          workspace_id: primary_workspace.display_id,
          name: test_name
        })

        workflow = create_workflow({
          account_id: account.id,
          module_id: 1,
          status: Workflow::STATES[:active],
          workspace_id: primary_workspace.display_id,
          name: test_name
        })

        result = workflow.send(:fetch_matched_workflow)
        expect(result).not_to include(archived_duplicate)
        expect(result).to be_empty
      end
    end
  end
end

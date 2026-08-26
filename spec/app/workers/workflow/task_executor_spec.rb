# frozen_string_literal: true
require 'spec_helper'
require Rails.root.join('spec/app/workers/workflow/shared_examples/base_executor_spec.rb')
RSpec.describe Workflow::Scheduled::TaskExecutor do

  include TicketHelper
  include WorkflowsHelper
  include Workflow::FunctionalDataUtil
  include ScheduledWorkflowHelper
  include Itil::ItilModuleHelper

  setup :activate_authlogic
  module_id = Workflow::WF_MODULES_LIST['ittask']
  ticket_module_id = Workflow::WF_MODULES_LIST['ticket']
  let(:module_name) { 'ittask' }
  let(:target) { 'task' }

  include_examples :BaseExecutor, { module_name: 'ittask' }
  include_examples :ScheduledWorkflowBehavioral, { module_name: 'ittask' }

  before(:each) do
    login_admin
    allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
  end

  before_all do
    @account = Account.find(@account.id).make_current
    ActsAsTenant.current_tenant = @account
    @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current

    @account.all_workflows.where(module_id: module_id).destroy_all
    @account.features.workflow.create
  end

  def entity_args
    @entity_args ||= { title: Faker::Name.name }
  end

  def create_schedule_workflow(workspace_id, module_id)
    workflow_hash = get_schedule_workflow_task_ticket_hash(workspace_id, module_id, entity_args)
    create_consolidated_workflow(workflow_hash)
  end

  def create_schedule_workflow_multiple_filter(workspace_id, module_id)
    workflow_hash = get_schedule_workflow_multiple_filter_task_ticket_hash(workspace_id, module_id, target, entity_args)
    create_consolidated_workflow(workflow_hash)
  end

  def create_schedule_workflow_with_reader(workspace_id, module_id)
    business_object, local_entity = create_test_bo
    allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
    allow(Lego::LegoRecord).to receive(:where).and_return(record_stub)
    workflow_hash = get_schedule_workflow_with_reader_task_ticket_hash(workspace_id, business_object.id, module_id, target, entity_args)
    create_consolidated_workflow(workflow_hash)
  end

  context 'Scheduled Workflow functional tests - Task' do
    it 'method - table_name' do
      executor = Workflow::Scheduled::TaskExecutor.new
      inputs = [1, 2, nil]
      inputs.each do |input|
        expect(executor.send(:table_name, input)).to eq('itil_tasks')
      end
    end
    it 'method - feature_enabled?' do
      executor = Workflow::Scheduled::TaskExecutor.new
      workflow = create_schedule_workflow(Workspace.current.display_id, module_id)
      inputs = [workflow]
      inputs.each do |input|
        expect(executor.send(:feature_enabled?, input)).to eq(true)
      end
      error_inputs = [Workflow::WfBase.new, nil, 1, '1']
      error_inputs.each do |input|
        expect { executor.send(:feature_enabled?, input) }.to raise_error
      end
    end
  end

  context 'Scheduled Workflow Behavioral tests - module Tasks' do
    it 'Fields filter' do
      ticket1 = create_entity(ticket_module_id)
      ticket2 = create_entity(ticket_module_id)
      ticket2.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]
      ticket2.save!(validate: false)
      title = entity_args[:title]
      task1 = create_task({ taskable_type: ticket1.class.name, taskable_id: ticket1.id, skip_validation: true, title: title })
      task2 = create_task({ taskable_type: ticket2.class.name, taskable_id: ticket2.id, skip_validation: true, title: Faker::Name.name })

      workflow_hash = get_schedule_workflow_task_hash(Workspace.current.display_id, module_id, entity_args)
      workflow = create_consolidated_workflow(workflow_hash)
      executor_class = initialize_executor(module_id)
      args = { account_id: @account.id, workflow_id: workflow.id }
      executor_class.new.perform(args)

      expect(task1.reload.status).to eq(3)
      expect(task2.reload.status).not_to eq(3)
    end
  end
end

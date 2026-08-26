# frozen_string_literal: true
require 'spec_helper'

describe Admin::TaskWorkflowsController do
  include TicketHelper
  include WorkflowsHelper
  include Itil::ItilModuleHelper
  include Itil::ReleaseHelper
  include Itil::ChangeHelper
  include Itil::ProblemHelper
  include GroupHelper
  include  Itil::AdminHelper
  include Itil::PlaceHoldersHelper
  include FormFieldTestHelper
  include(::Ticket::TicketTaskTestHelper)
  include WorkspaceHelper
  include ItamSpecHelper

  setup :activate_authlogic
  let(:workflows_type) { 'task_workflows'.freeze }
  let(:module_name) { 'task'.freeze }
  before(:each) do
    login_admin
    allow_any_instance_of(Itil::ItTask).to receive(:ola_enabled?).and_return(false)
  end

  before_all do
    ActsAsTenant.current_tenant = @account
    @account.features.workflow.create
    @itil_module_feature = @account.features_included? :itil_modules
    @account.features.itil_modules.create unless @itil_module_feature
    @account.ticket_fields.action_fields.destroy_all
  end

  it_should_behave_like :SubflowValidations, { current_module_id: 6, slack_pagerduty: false }
  it_should_behave_like :LoopSubflowValidations, { current_module_id: 6 }

  it 'should have ticket as default parent' do
    post 'create', params: { name: Faker::Name.name, description: Faker::Lorem.sentence(word_count: 2) }, format: :json

    expect(response).to have_http_status(:success)
    body = JSON.parse(response.body)
    expect(body['status']).to eq(true)
    expect(body.dig('item', 'additional_config', 'task_parent_id')).to eq(1)
  end

  it 'should create task with ticket as parent' do
    post 'create', params: { name: Faker::Name.name, description: Faker::Lorem.sentence(word_count: 2), task_parent_id: 1 }, format: :json

    expect(response).to have_http_status(:success)
    body = JSON.parse(response.body)
    expect(body['status']).to eq(true)
    expect(body.dig('item', 'additional_config', 'task_parent_id')).to eq(1)
  end

  it 'should create task with problem as parent' do
    post 'create', params: { name: Faker::Name.name, description: Faker::Lorem.sentence(word_count: 2), task_parent_id: 2 }, format: :json

    expect(response).to have_http_status(:success)
    body = JSON.parse(response.body)
    expect(body['status']).to eq(true)
    expect(body.dig('item', 'additional_config', 'task_parent_id')).to eq(2)
  end

  it 'should create task with change as parent' do
    post 'create', params: { name: Faker::Name.name, description: Faker::Lorem.sentence(word_count: 2), task_parent_id: 3 }, format: :json

    expect(response).to have_http_status(:success)
    body = JSON.parse(response.body)
    expect(body['status']).to eq(true)
    expect(body.dig('item', 'additional_config', 'task_parent_id')).to eq(3)
  end

  it 'should create task with release as parent' do
    post 'create', params: { name: Faker::Name.name, description: Faker::Lorem.sentence(word_count: 2), task_parent_id: 4 }, format: :json

    expect(response).to have_http_status(:success)
    body = JSON.parse(response.body)
    expect(body['status']).to eq(true)
    expect(body.dig('item', 'additional_config', 'task_parent_id')).to eq(4)
  end

  it 'should return workflows' do
    post 'create', params: { name: Faker::Name.name, description: Faker::Lorem.sentence(word_count: 2), workflow_type: nil }, format: :json
    expect(response).to have_http_status(:success)

    get :index, params: { workspace_id: Workspace.primary_workspace_display_id }
    expect(response).to have_http_status(:success)
    body = JSON.parse(response.body)
    expect(body.length).to be >= 0
  end

  it 'should show workflow' do
    post 'create', params: { name: Faker::Name.name, description: Faker::Lorem.sentence(word_count: 2) }, format: :json
    expect(response).to have_http_status(:success)

    get 'show', params: { id: @account.workflows.ittask_workflows.last.id }, format: :html
    expect(response).to have_http_status(:success)
  end

  it 'should show workflow with task planning fields and wlm enabled' do
    allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
    planned_fields = [{ label: 'Planned Start Date', name: 'planned_start_date', placeholder: '', type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date], default: true, field_options: { required_for_create: false, required_for_closure: false } },
                      { label: 'Planned End Date', name: 'planned_end_date', placeholder: '', type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date], default: true, field_options: { required_for_create: false, required_for_closure: false } },
                      { label: 'Planned Effort', name: 'planned_effort', placeholder: '', type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], default: true, field_options: { required_for_create: false, required_for_closure: false } }]
    %w[Ticket Problem Change Release].each do |mod|
      it_task_form = Account.current.service_forms.find_by(name: "#{mod} Task Form")
      next if it_task_form.blank?
      planned_fields.each do |field|
        it_task_form.create_field(field)
      end
    end
    post 'create', params: { name: Faker::Name.name, description: Faker::Lorem.sentence(word_count: 2) }, format: :json
    expect(response).to have_http_status(:success)

    get 'show', params: { id: @account.workflows.ittask_workflows.last.id }, format: :html
    expect(response).to have_http_status(:success)
    %w[Ticket Problem Change Release].each do |mod|
      it_task_form = Account.current.service_forms.find_by(name: "#{mod} Task Form")
      next if it_task_form.blank?
      %w[planned_start_date planned_end_date planned_effort].each do |field_name|
        field = it_task_form.find_field_by(:name, field_name)
        next if field.blank?
        it_task_form.delete_field(field.id)
      end
    end
    allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(false)
  end

  it 'should activate workflow' do
    post 'create', params: { name: Faker::Name.name, description: Faker::Lorem.sentence(word_count: 2) }, format: :json
    expect(response).to have_http_status(:success)

    workflow_id = @account.workflows.ittask_workflows.last.id
    put :activate_deactivate,  params: { wf_base: { status: Workflow::STATES[:active] }, id: workflow_id }, format: :html
    expect(response).to have_http_status(:redirect)
  end

  describe 'task with parent itil' do
    before_all do
      @account.features.itil_modules.destroy
    end

    it 'should return feature not supported error' do
      post 'create', params: { name: Faker::Name.name, description: Faker::Lorem.sentence(word_count: 2), task_parent_id: 2 }, format: :json

      expect(response).to have_http_status(:success)
      expect(response.body).to include 'feature is not supported in your plan'
    end
  end

  describe 'Ticket task workflow events' do

    before_all do
      @group = create_group_with_agents(@account, { agent_list: [@agent.id]})
      @ticket = create_ticket
    end

    before(:each) do
      # Stub external service dependencies to prevent destroy failures
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:remove_schedule).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:handle_dependencies).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:remove_kairos_schedule).and_return(true)

      # ItTask#set_base_values can clear owner_id when the assignee is a business agent; that skips workflow
      # and makes owner/status expectations flaky (suite data / order).
      allow(@agent).to receive(:business_agent?).and_return(false)

      # Isolate from suite-order leakage: large Current.wf_event_trigger_ids makes
      # Workflow::ProcessExecution exit early instead of applying actions (see worker).
      Current.wf_event_trigger_ids = nil

      @account.workflows.destroy_all
    end

    it 'should trigger workflow when task created for a ticket' do
      @workflow = create_workflow({ account_id: @account.id, module_id: 6, additional_config: { task_parent_id: 1 }, name: 'set group on task creation'})
      put :event, format: :json, params: { id: @workflow.id, wf_node: 1, label: 'Task is created', c: 1, r: 1,
                token: @workflow.updated_at.to_i, data: { events: [{ name: 'task_action', value: 'create' }] }.to_json}
      # Event updates workflow.updated_at; node must use a fresh token (validate_request compares to DB).
      @workflow.reload
      put :node, format: :json, params: { id: @workflow.id, token: @workflow.updated_at.to_i, label: 'Task is created', wf_node: 40001 , stage_id: 1, prev_node: {id: 1},
                data: action_hash(40001, 'task', 'set group', 'group_id', @group.id)[:data].to_json, c: 2, r: 1 }
      put :activate_deactivate,  params: { wf_base: { status: Workflow::STATES[:active] }, id: @workflow.id }

      Sidekiq::Testing.inline! do
        @agent.make_current
        task = create_task(user_id: @agent.id,
            taskable_id: @ticket.id,
            taskable_type: @ticket.class.name,
            title: Faker::Lorem.sentence,
            description: Faker::Lorem.paragraph,
            status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
            owner_id: @agent.id)
        expect(task.group_id).to be_eql(nil)
        expect(task.reload.group_id).to eql(@group.id)
        task.destroy
      end
    end

    it 'should trigger workflow when task updated for a ticket' do
      @workflow = create_workflow({ account_id: @account.id, module_id: 6, additional_config: { task_parent_id: 1 }, name: 'set group on task update'})
      put :event, format: :json, params: { id: @workflow.id, wf_node: 1, label: 'Task is updated', c: 1, r: 1,
                token: @workflow.updated_at.to_i, data: { events: [{ name: 'task_action', value: 'update' }] }.to_json}
      # Event updates workflow.updated_at; node must use a fresh token (validate_request compares to DB).
      # Without reload, a second-boundary crossing makes put :node fail token validation, the action
      # node never persists, and the workflow has no action to set group_id (got nil, expected @group.id).
      @workflow.reload
      put :node, format: :json, params: { id: @workflow.id, token: @workflow.updated_at.to_i, label: 'Task is updated', wf_node: 40001 , stage_id: 1, prev_node: {id: 1},
                data: action_hash(40001, 'task', 'set group', 'group_id', @group.id)[:data].to_json, c: 2, r: 1 }
      put :activate_deactivate,  params: { wf_base: { status: Workflow::STATES[:active] }, id: @workflow.id }

      task = nil
      Sidekiq::Testing.inline! do
        @agent.make_current
        task = create_task(user_id: @agent.id,
            taskable_id: @ticket.id,
            taskable_type: @ticket.class.name,
            title: Faker::Lorem.sentence,
            description: Faker::Lorem.paragraph,
            status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
            owner_id: @agent.id)
        expect(task.group_id).to be_eql(nil)
        # Must change description deterministically: same Faker value can skip save/callbacks and skip workflow.
        task.update_attribute(:description, "#{task.description} wf-update-#{SecureRandom.hex(4)}")
        expect(task.reload.group_id).to eql(@group.id)
      end
      task.destroy
      @workflow.destroy
    end

    it 'should trigger workflow when task group changed from none to Any' do
      @workflow = create_workflow({ account_id: @account.id, module_id: 6, additional_config: { task_parent_id: 1 }, name: 'change status on task update'})
      put :event, format: :json, params: { id: @workflow.id, wf_node: 1, label: 'Task is group updated', c: 1, r: 1,
                token: @workflow.updated_at.to_i, data: { events: [{ name: 'group_id', from: '', to: '--' }] }.to_json}
      # Event updates workflow.updated_at; node must use a fresh token (validate_request compares to DB).
      @workflow.reload
      put :node, format: :json, params: { id: @workflow.id, token: @workflow.updated_at.to_i, label: 'Task is updated', wf_node: 40001 , stage_id: 1, prev_node: {id: 1},
                data: action_hash(40001, 'task', 'set status', 'status', 2)[:data].to_json, c: 2, r: 1 }
      put :activate_deactivate,  params: { wf_base: { status: Workflow::STATES[:active] }, id: @workflow.id }

      task = create_task(user_id: @agent.id,
                         taskable_id: @ticket.id,
                         taskable_type: @ticket.class.name,
                         title: Faker::Lorem.sentence,
                         description: Faker::Lorem.paragraph,
                         status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
                         owner_id: @agent.id)
      Sidekiq::Testing.inline! do
        @agent.make_current
        expect(task.status).to eql(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open])
        task.update_attribute(:group_id, @group.id)
        expect(task.reload.status).to eql(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
      end
      task.destroy
    end

    it 'should trigger workflow when task group changed from any to Any' do
      @group2 = create_group_with_agents(@account, {agent_list: [@agent.id]})
      @workflow = create_workflow({ account_id: @account.id, module_id: 6, additional_config: { task_parent_id: 1 }, name: 'change status on task update'})
      put :event, format: :json, params: { id: @workflow.id, wf_node: 1, label: 'Task is group updated', c: 1, r: 1,
                token: @workflow.updated_at.to_i, data: { events: [{ name: 'group_id', from: '--', to: '--' }] }.to_json}
      # Event updates workflow.updated_at; node must use a fresh token (validate_request compares to DB).
      @workflow.reload
      put :node, format: :json, params: { id: @workflow.id, token: @workflow.updated_at.to_i, label: 'Task status changed', wf_node: 40001 , stage_id: 1, prev_node: {id: 1},
                data: action_hash(40001, 'task', 'set status', 'status', 2)[:data].to_json, c: 2, r: 1 }
      put :activate_deactivate,  params: { wf_base: { status: Workflow::STATES[:active] }, id: @workflow.id }

      task = create_task(user_id: @agent.id,
               taskable_id: @ticket.id,
               taskable_type: @ticket.class.name,
               title: Faker::Lorem.sentence,
               description: Faker::Lorem.paragraph,
               status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
               owner_id: @agent.id,
               group_id: @group.id)
      Sidekiq::Testing.inline! do
        @agent.make_current
        expect(task.group_id).to eql(@group.id)
        expect(task.status).to eql(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open])
        task.update_attribute(:group_id, @group2.id)
        expect(task.reload.status).to eql(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
      end
      task.destroy
      @group2.destroy
    end

    it 'should trigger workflow when task agent changed from none to Any' do
      @workflow = create_workflow({ account_id: @account.id, module_id: 6, additional_config: { task_parent_id: 1 }, name: 'change status on task update'})
      put :event, format: :json, params: { id: @workflow.id, wf_node: 1, label: 'Task is updated', c: 1, r: 1,
                token: @workflow.updated_at.to_i, data: { events: [{ name: 'owner_id', from: '', to: '--' }] }.to_json}
      # Event updates workflow.updated_at; node must use a fresh token (validate_request compares to DB).
      @workflow.reload
      put :node, format: :json, params: { id: @workflow.id, token: @workflow.updated_at.to_i, label: 'Task is updated', wf_node: 40001 , stage_id: 1, prev_node: {id: 1},
                data: action_hash(40001, 'task', 'set status', 'status', 2)[:data].to_json, c: 2, r: 1 }
      put :activate_deactivate,  params: { wf_base: { status: Workflow::STATES[:active] }, id: @workflow.id }

      task = create_task(user_id: @agent.id,
               taskable_id: @ticket.id,
               taskable_type: @ticket.class.name,
               title: Faker::Lorem.sentence,
               description: Faker::Lorem.paragraph,
               status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
               group_id: @group.id)
      Sidekiq::Testing.inline! do
        @agent.make_current
        expect(task.owner_id).to be_nil
        expect(task.status).to eql(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open])
        expect(task.group_id).to eql(@group.id)
        task.update_attribute(:owner_id, @agent.id)
        task.reload
        expect(task.owner_id).to eql(@agent.id)
        expect(task.status).to eql(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
      end
      task.destroy
    end

    it 'should trigger workflow when task due date changed' do
      @workflow = create_workflow({ account_id: @account.id, module_id: 6, additional_config: { task_parent_id: 1 }, name: 'change status on task update'})
      put :event, format: :json, params: { id: @workflow.id, wf_node: 1, label: 'Task is updated', c: 1, r: 1,
                token: @workflow.updated_at.to_i, data: { events: [{ name: 'due_date' }] }.to_json}
      # Event updates workflow.updated_at; node must use a fresh token (validate_request compares to DB).
      @workflow.reload
      put :node, format: :json, params: { id: @workflow.id, token: @workflow.updated_at.to_i, label: 'Task is updated', wf_node: 40001 , stage_id: 1, prev_node: {id: 1},
                data: action_hash(40001, 'task', 'set status', 'status', 2)[:data].to_json, c: 2, r: 1 }
      put :activate_deactivate,  params: { wf_base: { status: Workflow::STATES[:active] }, id: @workflow.id }

      task = create_task(user_id: @agent.id,
               taskable_id: @ticket.id,
               taskable_type: @ticket.class.name,
               title: Faker::Lorem.sentence,
               description: Faker::Lorem.paragraph,
               status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
               owner_id: @agent.id,
               notify_before: 0)
      stub_request(:delete, delete_task_schedules_url_pattern).to_return(body: '', headers: {content_type: 'application/json'}, status: 200)
      Sidekiq::Testing.inline! do
        @agent.make_current
        expect(task.status).to eql(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open])
        task.update_attribute(:due_date, Time.zone.now + 3600)
        expect(task.reload.status).to eql(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
      end
      task.destroy
    end

    it 'should trigger workflow when task status changed from open to inprogress' do
      @workflow = create_workflow({ account_id: @account.id, module_id: 6, additional_config: { task_parent_id: 1 }, name: 'change status on task update'})
      put :event, format: :json, params: { id: @workflow.id, wf_node: 1, label: 'Task is updated', c: 1, r: 1,
                token: @workflow.updated_at.to_i, data: { events: [{'name':'status', 'from':'1', 'to':'2'}] }.to_json}
      # Event updates workflow.updated_at; node must use a fresh token (validate_request compares to DB).
      @workflow.reload
      put :node, format: :json, params: { id: @workflow.id, token: @workflow.updated_at.to_i, label: 'Task is updated', wf_node: 40001 , stage_id: 1, prev_node: {id: 1},
                data: action_hash(40001, 'task', 'set group', 'group_id', @group.id)[:data].to_json, c: 2, r: 1 }
      put :activate_deactivate,  params: { wf_base: { status: Workflow::STATES[:active] }, id: @workflow.id }

      task = create_task(user_id: @agent.id,
               taskable_id: @ticket.id,
               taskable_type: @ticket.class.name,
               title: Faker::Lorem.sentence,
               description: Faker::Lorem.paragraph,
               status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
               notify_before: 0)
      stub_request(:delete, delete_task_schedules_url_pattern).to_return(body: '', headers: {content_type: 'application/json'}, status: 200)
      Sidekiq::Testing.inline! do
        expect(task.group_id).to be_eql(nil)
        expect(task.status).to eql(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open])
        task.update_attribute(:status, Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
      end
      expect(task.reload.group_id).to eql(@group.id)
      task.destroy
    end
  end

  context 'Placeholders test' do
    it 'should show the planned attributes placeholders with exp node' do
      begin
        allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
        placeholders = task_placeholders
        nested_vals = [[['{{problem.planned_start_date_iso}}', "#{I18n.t('itil.problem.fields.planned_start_date')} ISO", "#{I18n.t('itil.email_notifications.placeholders.planned_start_date', module: :Problem)}_iso", 'planned_start_date_iso']], [['{{problem.planned_end_date_iso}}', "#{I18n.t('itil.problem.fields.planned_end_date')} ISO", "#{I18n.t('itil.email_notifications.placeholders.planned_end_date', module: :Problem)}_iso", 'planned_end_date_iso']]]
        expect(placeholders[:tasks]).to include(['{{ittask.planned_start_date}}', I18n.t('itil.task.planned_start_date'), I18n.t('itil.email_notifications.tooltips.task.planned_start_date'), 'task_planned_start_date'])
        expect(placeholders[:tasks]).to include(['{{ittask.planned_end_date}}', I18n.t('itil.task.planned_end_date'), I18n.t('itil.email_notifications.tooltips.task.planned_end_date'), 'task_planned_end_date'])
      end
    end

    it 'should show the planned attributes placeholders without exp node' do
      begin
        allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
        placeholders = task_placeholders
        nested_vals = [[], []]
        expect(placeholders[:tasks]).to include(['{{ittask.planned_start_date}}', I18n.t('itil.task.planned_start_date'), I18n.t('itil.email_notifications.tooltips.task.planned_start_date'), 'task_planned_start_date'])
        expect(placeholders[:tasks]).to include(['{{ittask.planned_end_date}}', I18n.t('itil.task.planned_end_date'), I18n.t('itil.email_notifications.tooltips.task.planned_end_date'), 'task_planned_end_date'])
      end
    end

    it 'should not show the planned attributes placeholders' do
      begin
        allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(false)
        placeholders = task_placeholders
        expect(placeholders[:tasks]).not_to include(['{{ittask.planned_start_date}}', I18n.t('itil.task.planned_start_date'), I18n.t('itil.email_notifications.tooltips.task.planned_start_date'), 'task_planned_start_date'])
        expect(placeholders[:tasks]).not_to include(['{{ittask.planned_end_date}}', I18n.t('itil.task.planned_end_date'), I18n.t('itil.email_notifications.tooltips.task.planned_end_date'), 'task_planned_end_date'])
      end
    end

    it 'should not show the custom fields attributes placeholders' do
      begin
        allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(false)
        allow(account).to receive(:safe_send).with('ticket_task_form').and_return(nil)
        placeholders = task_placeholders('ticket')
        expect(placeholders[:tasks]).not_to include(['{{ittask.planned_start_date}}', I18n.t('itil.task.planned_start_date'), I18n.t('itil.email_notifications.tooltips.task.planned_start_date'), 'task_planned_start_date'])
        expect(placeholders[:tasks]).not_to include(['{{ittask.planned_end_date}}', I18n.t('itil.task.planned_end_date'), I18n.t('itil.email_notifications.tooltips.task.planned_end_date'), 'task_planned_end_date'])
      end
    end

    context 'Task Sequencing placeholders' do
      it 'should show stack_rank in ticket task placeholders when task_sequencing' do
        placeholders = task_placeholders('ticket')
        expect(placeholders[:tasks]).to include(['{{ittask.stack_rank}}', I18n.t('itil.email_notifications.placeholders.task.stack_rank'), I18n.t('itil.email_notifications.tooltips.task.stack_rank') , 'task_stack_rank'])
      end

      it 'should show stack_rank in problem task placeholders when both task sequencing and ember problem is enabled' do
        placeholders = task_placeholders('problem')
        expect(placeholders[:tasks]).to include(['{{ittask.stack_rank}}', I18n.t('itil.email_notifications.placeholders.task.stack_rank'), I18n.t('itil.email_notifications.tooltips.task.stack_rank') , 'task_stack_rank'])
      end

      it 'should show stack_rank in change task placeholders' do
        placeholders = task_placeholders('change')
        expect(placeholders[:tasks]).to include(['{{ittask.stack_rank}}', I18n.t('itil.email_notifications.placeholders.task.stack_rank'), I18n.t('itil.email_notifications.tooltips.task.stack_rank') , 'task_stack_rank'])
      end

      it 'should show stack_rank in release task placeholders when release ember is enabled' do
        placeholders = task_placeholders('release')
        expect(placeholders[:tasks]).to include(['{{ittask.stack_rank}}', I18n.t('itil.email_notifications.placeholders.task.stack_rank'), I18n.t('itil.email_notifications.tooltips.task.stack_rank') , 'task_stack_rank'])
      end
    end
  end

  describe 'Task workflow execution looping scenario' do
    before_all do
      Workflow::ProcessExecution.clear
    end

    before(:each) do
      # Stub external service dependencies to prevent destroy failures
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:remove_schedule).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:handle_dependencies).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:remove_kairos_schedule).and_return(true)

      @account.all_workflows.destroy_all
      @account.all_workflows.reload
    end

    after(:each) do
      @parent_workflow&.destroy
      @task_workflow&.destroy
    end

    it 'should trigger task workflow when task created from a ticket workflow' do
      @parent_workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
      @task_workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ittask'], additional_config: { task_parent_id: 1 } })

      params = { event_label: 'priority is updated',
        node_label: 'update ticket priority', event: { name: 'priority', from: '--', to: '--'},
        target: 'ticket',
        action: { name: :add_task,
                title: 'Task created from Ticket WF',
                note: Faker::Lorem.paragraph,
                group_belongs: '',
                assign_to: '',
                due_in: '1800',
                notify_before: '0',
                add_task0: 'Task created from Ticket WF',
                identity: 'add_task0'
              }
            }
      update_workflow(@parent_workflow, params)

      @test_ticket = create_ticket

      params = { event_label: 'task is created',
        node_label: 'Task created', event: { name: 'task_action', value: 'create'},
        target: 'parent_ticket',
        action: { name: :priority,
                value: Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN[:urgent]
              }
            }
      update_workflow(@task_workflow, params)

      @test_ticket.update_attribute(:priority, Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN[:medium])

      Sidekiq::Testing.inline! do
        expect(@test_ticket.itil_tasks.length).to be_eql(0)
        expect(@test_ticket.priority).to be_eql(Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN[:medium])
        @test_ticket.update_attribute(:priority, Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN[:low])

        # After workflow executed
        expect(@test_ticket.reload.priority).to eql(Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN[:urgent])
        expect(@test_ticket.itil_tasks.length).to be_eql(1)
      end
      @test_ticket.destroy
    end

    it 'should trigger ticket workflow when ticket is updated from Task workflow' do
      @parent_workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
      @task_workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ittask'], additional_config: { task_parent_id: 1 } })
      params = { event_label: 'priority is updated',
        node_label: 'update ticket priority', event: { name: 'priority', from: '--', to: '--'},
        target: 'ticket',
        action: { name: :add_task,
                title: 'Task created from Ticket WF',
                note: Faker::Lorem.paragraph,
                group_belongs: '',
                assign_to: '',
                due_in: '1800',
                notify_before: '0',
                add_task0: 'Task created from Ticket WF',
                identity: 'add_task0'
              }
            }
      update_workflow(@parent_workflow, params)
      params = { event_label: 'task is created',
        node_label: 'Task created', event: { name: 'task_action', value: 'create'},
        target: 'parent_ticket',
        action: { name: :priority,
                value: Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN[:urgent]
              }
            }
      update_workflow(@task_workflow, params)
      @test_ticket = create_ticket

      Sidekiq::Testing.inline! do
        create_task(user_id: @agent.id,
            taskable_id: @test_ticket.id,
            taskable_type: @test_ticket.class.name,
            title: Faker::Lorem.sentence,
            description: Faker::Lorem.paragraph,
            status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
            owner_id: @agent.id)

        # After workflow executed
        @test_ticket.reload
        expect(@test_ticket.itil_tasks.length).to be_eql(2)
        expect(@test_ticket.priority).to eql(Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN[:urgent])
      end
      @test_ticket.destroy
    end

    it 'should trigger task workflow when task created from a problem workflow' do
      @parent_workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['problem'] })
      @task_workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ittask'], additional_config: { task_parent_id: 2 } })
      params = { event_label: 'impact is updated',
        node_label: 'update problem impact', event: { name: 'impact', from: '--', to: '--'},
        target: 'problem',
        action: { name: :add_task,
                title: 'Task created from problem WF',
                note: Faker::Lorem.paragraph,
                group_belongs: '',
                assign_to: '',
                due_in: '36000',
                notify_before: '0',
                add_task0: 'Task created from problem WF',
                identity: 'add_task0'
              }
            }
      update_workflow(@parent_workflow, params)

      @test_problem = create_problem

      params = { event_label: 'task is created',
        node_label: 'Task created', event: { name: 'task_action', value: 'create'},
        target: 'parent_problem',
        action: { name: :impact,
                value: Itil::Problem::IMPACT_KEYS_BY_TOKEN[:high]
              }
            }
      update_workflow(@task_workflow, params)

      @test_problem.update_attribute(:impact, Itil::Problem::IMPACT_KEYS_BY_TOKEN[:low])

      Sidekiq::Testing.inline! do
        expect(@test_problem.itil_tasks.length).to be_eql(0)
        expect(@test_problem.impact).to be_eql(Itil::Problem::IMPACT_KEYS_BY_TOKEN[:low])
        @test_problem.update_attribute(:impact, Itil::Problem::IMPACT_KEYS_BY_TOKEN[:medium])

        # After workflow executed
        @test_problem.reload
        expect(@test_problem.itil_tasks.length).to be_eql(1)
        expect(@test_problem.impact).to eql(Itil::Problem::IMPACT_KEYS_BY_TOKEN[:high])
      end
      @test_problem.destroy
    end

    it 'should trigger Problem workflow when Problem is updated from Task workflow' do
      @parent_workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['problem'] })
      @task_workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ittask'], additional_config: { task_parent_id: 2 } })
      params = { event_label: 'impact is updated',
        node_label: 'update problem impact', event: { name: 'impact', from: '--', to: '--'},
        target: 'problem',
        action: { name: :add_task,
                title: 'Task created from problem WF',
                note: Faker::Lorem.paragraph,
                group_belongs: '',
                assign_to: '',
                due_in: '36000',
                notify_before: '0',
                add_task0: 'Task created from problem WF',
                identity: 'add_task0'
              }
            }
      update_workflow(@parent_workflow, params)

      @test_problem = create_problem

      params = { event_label: 'task is created',
        node_label: 'Task created', event: { name: 'task_action', value: 'create'},
        target: 'parent_problem',
        action: { name: :impact,
                value: Itil::Problem::IMPACT_KEYS_BY_TOKEN[:high]
              }
            }
      update_workflow(@task_workflow, params)

      @test_problem.update_attribute(:impact, Itil::Problem::IMPACT_KEYS_BY_TOKEN[:low])

      Sidekiq::Testing.inline! do
        expect(@test_problem.impact).to be_eql(Itil::Problem::IMPACT_KEYS_BY_TOKEN[:low])
        create_task(user_id: @agent.id,
            taskable_id: @test_problem.id,
            taskable_type: @test_problem.class.name,
            title: Faker::Lorem.sentence,
            description: Faker::Lorem.paragraph,
            status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
            owner_id: @agent.id)

        # After workflow executed
        @test_problem.reload
        expect(@test_problem.itil_tasks.length).to be_eql(2)
        expect(@test_problem.impact).to eql(Itil::Problem::IMPACT_KEYS_BY_TOKEN[:high])
      end
      @test_problem.destroy
    end

    it 'should trigger task workflow when task created from a change workflow' do
      @parent_workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['change'] })
      @task_workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ittask'], additional_config: { task_parent_id: 3 } })
      params = { event_label: 'impact is updated',
        node_label: 'update change impact', event: { name: 'impact', from: '--', to: '--'},
        target: 'change',
        action: { name: :add_task,
                title: 'Task created from change WF',
                note: Faker::Lorem.paragraph,
                group_belongs: '',
                assign_to: '',
                due_in: '36000',
                notify_before: '0',
                add_task0: 'Task created from change WF',
                identity: 'add_task0'
              }
            }
      update_workflow(@parent_workflow, params)

      @test_change = create_change

      params = { event_label: 'task is created',
        node_label: 'Task created', event: { name: 'task_action', value: 'create'},
        target: 'parent_change',
        action: { name: :impact,
                value: Itil::Change::IMPACT_KEYS_BY_TOKEN[:high]
              }
            }
      update_workflow(@task_workflow, params)

      @test_change.update_attribute(:impact, Itil::Change::IMPACT_KEYS_BY_TOKEN[:low])

      Sidekiq::Testing.inline! do
        expect(@test_change.itil_tasks.length).to be_eql(0)
        expect(@test_change.impact).to be_eql(Itil::Change::IMPACT_KEYS_BY_TOKEN[:low])
        @test_change.update_attribute(:impact, Itil::Change::IMPACT_KEYS_BY_TOKEN[:medium])

        # After workflow executed
        @test_change.reload
        expect(@test_change.itil_tasks.length).to be_eql(1)
        expect(@test_change.impact).to eql(Itil::Change::IMPACT_KEYS_BY_TOKEN[:high])
      end
      @test_change.destroy
    end

    it 'should trigger Change workflow when Change is updated from Task workflow' do
      @parent_workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['change'] })
      @task_workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ittask'], additional_config: { task_parent_id: 3 } })
      params = { event_label: 'impact is updated',
        node_label: 'update change impact', event: { name: 'impact', from: '--', to: '--'},
        target: 'change',
        action: { name: :add_task,
                title: 'Task created from change WF',
                note: Faker::Lorem.paragraph,
                group_belongs: '',
                assign_to: '',
                due_in: '36000',
                notify_before: '0',
                add_task0: 'Task created from change WF',
                identity: 'add_task0'
              }
            }
      update_workflow(@parent_workflow, params)

      @test_change = create_change

      params = { event_label: 'task is created',
        node_label: 'Task created', event: { name: 'task_action', value: 'create'},
        target: 'parent_change',
        action: { name: :impact,
                value: Itil::Change::IMPACT_KEYS_BY_TOKEN[:high]
              }
            }
      update_workflow(@task_workflow, params)

      @test_change.update_attribute(:impact, Itil::Change::IMPACT_KEYS_BY_TOKEN[:low])

      Sidekiq::Testing.inline! do
        expect(@test_change.impact).to be_eql(Itil::Change::IMPACT_KEYS_BY_TOKEN[:low])
        create_task(user_id: @agent.id,
            taskable_id: @test_change.id,
            taskable_type: @test_change.class.name,
            title: Faker::Lorem.sentence,
            description: Faker::Lorem.paragraph,
            status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
            owner_id: @agent.id)

        # After workflow executed
        @test_change.reload
        expect(@test_change.itil_tasks.length).to be_eql(2)
        expect(@test_change.impact).to eql(Itil::Change::IMPACT_KEYS_BY_TOKEN[:high])
      end
      @test_change.destroy
    end

    it 'should trigger task workflow when task created from a release workflow' do
      @parent_workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['release'] })
      @task_workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ittask'], additional_config: { task_parent_id: 4 } })
      params = { event_label: 'priority is updated',
        node_label: 'update release priority', event: { name: 'priority', from: '--', to: '--'},
        target: 'release',
        action: { name: :add_task,
                title: 'Task created from release WF',
                note: Faker::Lorem.paragraph,
                group_belongs: '',
                assign_to: '',
                due_in: '1800',
                notify_before: '0',
                add_task0: 'Task created from release WF',
                identity: 'add_task0'
              }
            }
      update_workflow(@parent_workflow, params)

      @test_release = create_release

      params = { event_label: 'task is created',
        node_label: 'Task created', event: { name: 'task_action', value: 'create'},
        target: 'parent_release',
        action: { name: :priority,
                value: Itil::Release::PRIORITY_KEYS_BY_TOKEN[:urgent]
              }
            }
      update_workflow(@task_workflow, params)

      @test_release.update_attribute(:priority, Itil::Release::PRIORITY_KEYS_BY_TOKEN[:medium])

      Sidekiq::Testing.inline! do
        expect(@test_release.itil_tasks.length).to be_eql(0)
        expect(@test_release.priority).to be_eql(Itil::Release::PRIORITY_KEYS_BY_TOKEN[:medium])
        @test_release.update_attribute(:priority, Itil::Release::PRIORITY_KEYS_BY_TOKEN[:low])

        # After workflow executed
        expect(@test_release.reload.priority).to eql(Itil::Release::PRIORITY_KEYS_BY_TOKEN[:urgent])
        expect(@test_release.itil_tasks.length).to be_eql(1)
      end
      @test_release.destroy
    end

    it 'should trigger release workflow when release is updated from Task workflow' do
      @parent_workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['release'] })
      @task_workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ittask'], additional_config: { task_parent_id: 4 } })
      params = { event_label: 'priority is updated',
        node_label: 'update release priority', event: { name: 'priority', from: '--', to: '--'},
        target: 'release',
        action: { name: :add_task,
                title: 'Task created from release WF',
                note: Faker::Lorem.paragraph,
                group_belongs: '',
                assign_to: '',
                due_in: '1800',
                notify_before: '0',
                add_task0: 'Task created from release WF',
                identity: 'add_task0'
              }
            }
      update_workflow(@parent_workflow, params)
      params = { event_label: 'task is created',
        node_label: 'Task created', event: { name: 'task_action', value: 'create'},
        target: 'parent_release',
        action: { name: :priority,
                value: Itil::Release::PRIORITY_KEYS_BY_TOKEN[:urgent]
              }
            }
      update_workflow(@task_workflow, params)
      @test_release = create_release

      Sidekiq::Testing.inline! do
        create_task(user_id: @agent.id,
            taskable_id: @test_release.id,
            taskable_type: @test_release.class.name,
            title: Faker::Lorem.sentence,
            description: Faker::Lorem.paragraph,
            status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
            owner_id: @agent.id)

        # After workflow executed
        @test_release.reload
        expect(@test_release.itil_tasks.length).to be_eql(2)
        expect(@test_release.priority).to eql(Itil::Release::PRIORITY_KEYS_BY_TOKEN[:urgent])
      end
      @test_release.destroy
    end
    # Add Trigger webhook case
  end

  context 'for custom fields' do

    before_all do
      Account.current.reload
      task_form_setup
      create_custom_fields
      Workspace.primary_workspace.make_current
      @ticket = create_ticket
    end

    before(:each) do
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ittask']).destroy_all
      # Avoid stale Memcache-backed task field lists so workflow actions are not stripped in
      # Va::TaskWfExecutionUtil#format_custom_field_in_task_params (active_fields must include the field name).
      @account.clear_task_fields_from_cache(:ticket)
      # Memcache clear does not reset Ruby memoization on the form; stale @fields can omit custom
      # fields until the next cold read (see Itil::ItTaskFieldHelper#invalidate_cache!).
      form = @account.ticket_task_form
      if form
        form.instance_variable_set(:@fields, nil)
        form.remove_instance_variable(:@flat_fields) if form.instance_variable_defined?(:@flat_fields)
        form.remove_instance_variable(:@flat_fields_by_id) if form.instance_variable_defined?(:@flat_fields_by_id)
      end
    end

    it 'create workflow with custom fields' do
      text_fields = @account.ticket_task_form.custom_fields.select { |f| f.field_type == :custom_text }
      custom_field = text_fields.find { |f| f.column_name.to_s == 'gf_blob01' } || text_fields.min_by(&:column_name)
      custom_text = Faker::Lorem.sentence
      @workflow = create_workflow({ account_id: @account.id, module_id: 6, additional_config: { task_parent_id: 1 }, name: 'set group on task update'})
      put :event, format: :json, params: { id: @workflow.id, wf_node: 1, label: 'Task is updated', c: 1, r: 1,
                token: @workflow.updated_at.to_i, data: { events: [{ name: 'task_action', value: 'update' }] }.to_json}
      # Event updates workflow.updated_at; node must use a fresh token (validate_request compares to DB).
      @workflow.reload
      put :node, format: :json, params: { id: @workflow.id, token: @workflow.updated_at.to_i, label: 'Task is updated', wf_node: 40001 , stage_id: 1, prev_node: {id: 1},
                data: { target: 'task', actions: [{name: custom_field.name, value: custom_text, field_type: custom_field.field_type}] }.to_json, c: 2, r: 1 }
      put :activate_deactivate,  params: { wf_base: { status: Workflow::STATES[:active] }, id: @workflow.id }

      task = create_task(user_id: @agent.id,
          taskable_id: @ticket.id,
          taskable_type: @ticket.class.name,
          title: Faker::Lorem.sentence,
          description: Faker::Lorem.paragraph,
          status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
          owner_id: @agent.id)
      Sidekiq::Testing.inline! do
        @agent.make_current
        expect(task.send(custom_field.name)).to be_eql(nil)
        task.update_attribute(:description, Faker::Lorem.paragraph)
        expect(task.reload.send(custom_field.name)).to eql(custom_text)
      end
      task.destroy
      @workflow.destroy
    end
  end

  it 'should configure change single lookup field in action node' do
    @account.change_fields.all_custom_fields.destroy_all
    lookup_field = create_change_lookup_field
    user_id = @account.agents.sample.user_id
    @workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ittask'] })
    create_event({wf_node: 1, data: {events: [{ name: 'task_action', value: 'create'}]}, flow: {}, label: 'Task is created', additional_config: {}}, @workflow.id)
    node_args = { label: 'Lookup Action', wf_node: 40001, data: {target: 'parent_change', actions: [{name: "#{lookup_field.column_name}", value: [user_id], field_type: lookup_field.field_type, setter: 'update_to_lf' }]} }
    @workflow.reload
    create_node(node_args, @workflow.main_event.id)
    @workflow.additional_config = { 1 => {c: 1, r: 1}, 40001 => {c: 2, r: 1} }
    @workflow.save
    @workflow.reload
    get :node_info, format: :json, params: { id: @workflow.id, wf_node: 40001, stage_id: 1 }
  end

  it 'should configure change single lookup field in condition node' do
    @account.change_fields.all_custom_fields.destroy_all
    lookup_field = create_change_lookup_field
    user_id = @account.agents.sample.user_id
    workflow_hash = {
        name: 'workflow testing', description: 'workflow testing',
        status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['ittask'], additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: {performer: {type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s}, events: [name: 'task_action', value: 'create']},
          flow: { 1 => 20001, 20001 => { 1 => 40001 } } , label: 'State impact',
          nodes: [
            filter_hash(20001, :any, 'change', "#{lookup_field.column_name}", 'includes_any', [user_id.to_s], Faker::Lorem.sentence(word_count: 1), lookup_field.field_type, :lookup_fields),
            action_hash(40001, 'task', 'set group', 'group_id', @group.id)
          ]
        }]
      }
    @workflow = create_consolidated_workflow(workflow_hash)
    get :node_info, format: :json, params: { id: @workflow.id, wf_node: 20001, stage_id: 1 }
  end

  context 'node_info with associated ci condition for d42 world' do

    it 'should fetch CI names for includes operator with values' do
      allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
      workflow_hash = {
        name: 'Test task is create4', description: Faker::Lorem.sentence,
        status: Workflow::STATES[:draft], position: nil, module_id: Workflow::WF_MODULES_LIST['ittask'], additional_config: {:task_parent_id => Va::TaskWfAutomationDefinition::TASK_PARENT_INVERTED[:ticket], 1 => {c: '1', r: '1'}, 2000 => {c: '2', r: '1'},  40001 => {c: '3', r: '1'} },
        events: [{
                   wf_node: 1, data: { performer: { type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}" }, events: [{ name: 'task_action', value: 'create'}]},
                   flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'Task is created',
                   nodes: [
                     filter_hash(20001, :any, 'ticket', 'associated_d42_business_service_ids', 'includes_any', %w(1 2), 'Associated Inventory business_service')
                   ]
                 }
        ]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      allow_any_instance_of(Itam::Services::Cmdb::BusinessServicesReader).to receive(:filter_and_pluck).with(anything).and_return(filter_and_pluck_response_of_business_services({1 => 'business_service1', 2 => 'business_service2'}))

      get :node_info, format: :json, params: { id: workflow.id, wf_node: 20001, stage_id: 1 }

      assert_response 200
      response_data = JSON.parse(response.body)
      expect(response_data['item']['data']['any'][0]['ci_names']).to be_eql([ [1, 'business_service1'], [2, 'business_service2'] ])
    ensure
      workflow&.destroy
    end

  end

  context 'System trigger' do
    it 'should trigger workflow when task created for a ticket' do
      BaseRedis.set_key(Itil::RedisKeys::WF_EXECUTION_LIMIT % {account_id: Account.current.id}, 100)
      @account.all_workflows.where(module_id: 6).destroy_all
      @account.features.system_trigger_workflow.create
      group = create_group_with_agents(@account, { agent_list: [@agent.id]})
      ticket = create_ticket

      workflow_hash = {
        name: 'Set group on task creation', description: 'workflow testing',
        status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['ittask'], additional_config: { task_parent_id: 1 },
        events: [{
          wf_node: 1, data: { performer: { type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}" }, events: [name: 'task_action', value: 'create']},
          flow: { 1 => 40001 } , label: 'set group',
          nodes: [
            action_hash(40001, 'task', 'set group', 'group_id', group.id)
          ]
        }]
      }
      create_consolidated_workflow(workflow_hash)

      sys_workflow_hash = {
        name: 'Set status on task updation', description: 'workflow testing',
        status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['ittask'], additional_config: { task_parent_id: 1 },
        events: [{
          wf_node: 1, data: {performer: {system_type: [RuleEngine::Performer::SYSTEM_PERFORMER_LIST[:event_workflows]]}, events: [name: 'task_action', value: 'update']},
          flow: { 1 => 40001 } , label: 'set status',
          nodes: [
            action_hash(40001, 'task', 'set status', 'status', Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
          ]
        }]
      }

      create_consolidated_workflow(sys_workflow_hash)
      Sidekiq::Testing.inline! do
        task = create_task(user_id: @agent.id,
            taskable_id: ticket.id,
            taskable_type: ticket.class.name,
            title: Faker::Lorem.sentence,
            description: Faker::Lorem.paragraph,
            status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
            owner_id: @agent.id)
        expect(task.group_id).to be_eql(nil)
        task.reload
        expect(task.group_id).to eql(group.id)
        expect(task.status).to eql(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
        task.destroy
      ensure
        @account.features.system_trigger_workflow.destroy
      end
    end

    it 'should fail when user is not present' do
      @account.all_workflows.where(module_id: 6).destroy_all
      @account.features.system_trigger_workflow.create
      ticket = create_ticket
      Thread.current[:observer_doer_id] = User.current.id

      task = create_task(user_id: @agent.id,
            taskable_id: ticket.id,
            taskable_type: ticket.class.name,
            title: Faker::Lorem.sentence,
            description: Faker::Lorem.paragraph,
            status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
            owner_id: @agent.id)

      allow(User).to receive(:current).and_return(nil)
      allow_any_instance_of(Itil::ItTask).to receive(:through_automator?).and_return(true)
      Sidekiq::Testing.inline! do
        task.status = Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress]
        task.save
        task.destroy
      end
    end
  end

  context 'Extend Special Nodes For Task' do
    include FormFieldTestHelper

    before(:each) do
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ittask']).destroy_all
    end

    def task_form_setup
      Account.current.ticket_task_form.destroy if Account.current.ticket_task_form
      ticket_task_form = Account.current.build_ticket_task_form(name: 'Ticket Task Form'.freeze, fields: FormService::ItTaskFields.get_default_fields)
      ticket_task_form.save!
    end

    def form
      Account.current.ticket_task_form
    end

    def field_class
      Itil::ItTaskFormField
    end

    def reader_action_hash(task_field_name)
      constructed_hash = action_hash(40002, 'task', 'Set Task Custom Field to Ticket Subject', task_field_name, 'name', 'custom_text')
      added_hash = {
        parent_type: 'reader',
        parent_value: '60001',
        multilevel_key: 'R1',
        multilevel_label: 'R1.Name'
      }
      constructed_hash[:data][:actions][0].merge!(added_hash)
      constructed_hash
    end

    def reader_field_hash
      [
        {1 => {1 => %w[bo_created_by bo_updated_by]}, 'DATE_TIME' => %w[bo_created_at bo_updated_at], 'NUMBER' => ['bo_display_id'], 'TEXT' => ['name']},
        {'bo_created_by' => 1, 'bo_updated_by' => 1, 'bo_created_at' => 'DATE_TIME', 'bo_updated_at' => 'DATE_TIME', 'bo_display_id' => 'NUMBER', 'name' => 'TEXT'},
        3505022,
      ]
    end

    def reader_record_hash
      { bo_created_by: '1', bo_display_id: '1', bo_updated_at: '2023-07-17T13:17:04.809Z', name: 'Testing Reader Placeholder', bo_updated_by: '1', bo_created_at: '2023-07-17T13:17:04.809Z'}
    end

    before_all do
      @account = Account.fetch_by_id(@account.id).make_current
      @account.features.business_object.create
      @account.enable_workflow_apps!
      task_form_setup
    end

    it 'should render show page' do
      post 'create', params: { name: Faker::Name.name, description: Faker::Lorem.sentence(word_count: 2) }, format: :json
      expect(response).to have_http_status(:success)
      get 'show', params: { id: @account.workflows.ittask_workflows.last.id }, format: :html
      expect(response).to have_http_status(:success)
    end

    it 'should set task closed at property when task is marked as completed through ScheduleEventExecution worker' do
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:handle_dependencies).and_return(true)
      ticket = create_ticket({subject: 'Testing task closed at updated through workflow nodes'})
      workflow_hash = {
        name: 'Test task closed_at updated ', description: 'validate closed_at updated when task completed',
        status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['ittask'], additional_config: {:task_parent_id => 1, 1 => {c: '1', r: '1'}, 40001 => {c: '2', r: '1'} },
        events: [{
                   wf_node: 1, data: { performer: { type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}" }, events: [{ name: 'task_action', value: 'update'}]},
                   flow: {1 => 40001 }, label: 'Task is updated',
                   nodes: [
                     { wf_node: 40001, label: 'set status as completed', data: { target: 'task', actions: [{ name: 'status', value: 3}]}}
                   ]
                 }
        ]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      task = create_task(user_id: @agent.id,
                           taskable_id: ticket.id,
                           taskable_type: ticket.class.name,
                           title: Faker::Lorem.sentence,
                           description: Faker::Lorem.paragraph,
                           status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
                           owner_id: @agent.id)
      worker_args = {
        id: '123',
        mod_id: task.id.to_s,
        mod_class: 'Itil::ItTask',
        workflow_id: workflow.id.to_s,
        event_id: workflow.events.first.id.to_s,
        node_type: 'timer',
        wf_event_trigger_ids: nil,
        observer_doer_id: User.current.id,
        observer_type: '',
        to_invoke: 'execute_timer_workflow',
        wf_process_id: '444031b8-acb1-4551-9a8c-06227dbec5d7',
        wf_jid: '904863f02bc7d681b878c323',
        exec_wf_count: '3',
        node_id: workflow.nodes.last.id.to_s,
        time_delay: '60',
        time_delay_format: 'seconds',
        central_log_job_id: 'fd62927a-d271-41f0-bbbc-bb6cf0ee3e74',
        digest: '3d4f67a0882d35313ac15d773859a3dc1accf3617c30e716ed480752eff2b4bd',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        controller: 'fdadmin/scheduled_jobs',
        action: 'execute_timer_workflow',
        scheduled_job: {},
        acts_as_tenant: true,
        portal_id: nil
      }
      Workflow::ScheduleEventExecution.new.perform(worker_args)
      task.reload
      expect(task.status).to eql(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed])
      expect(task.closed_at).to be_present
    ensure
      task.destroy
      ticket.destroy
      workflow.destroy
    end

    it 'should not execute workflow action ( task closed at ) when no system_changes_present through ScheduleEventExecution worker' do
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:handle_dependencies).and_return(true)
      allow_any_instance_of(Va::Util).to receive(:system_changes_present?).and_return(false)
      ticket = create_ticket({subject: 'Testing task closed at updated through workflow nodes'})
      workflow_hash = {
        name: 'Test task closed_at updated ', description: 'validate closed_at updated when task completed',
        status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['ittask'], additional_config: {:task_parent_id => 1, 1 => {c: '1', r: '1'}, 40001 => {c: '2', r: '1'} },
        events: [{
                   wf_node: 1, data: { performer: { type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}" }, events: [{ name: 'task_action', value: 'update'}]},
                   flow: {1 => 40001 }, label: 'Task is updated',
                   nodes: [
                     { wf_node: 40001, label: 'set status as completed', data: { target: 'task', actions: [{ name: 'status', value: 3}]}}
                   ]
                 }
        ]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      task = create_task(user_id: @agent.id,
                         taskable_id: ticket.id,
                         taskable_type: ticket.class.name,
                         title: Faker::Lorem.sentence,
                         description: Faker::Lorem.paragraph,
                         status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
                         owner_id: @agent.id)
      worker_args = {
        id: '123',
        mod_id: task.id.to_s,
        mod_class: 'Itil::ItTask',
        workflow_id: workflow.id.to_s,
        event_id: workflow.events.first.id.to_s,
        node_type: 'timer',
        wf_event_trigger_ids: nil,
        observer_doer_id: User.current.id,
        observer_type: '',
        to_invoke: 'execute_timer_workflow',
        wf_process_id: '444031b8-acb1-4551-9a8c-06227dbec5d7',
        wf_jid: '904863f02bc7d681b878c323',
        exec_wf_count: '3',
        node_id: workflow.nodes.last.id.to_s,
        time_delay: '60',
        time_delay_format: 'seconds',
        central_log_job_id: 'fd62927a-d271-41f0-bbbc-bb6cf0ee3e74',
        digest: '3d4f67a0882d35313ac15d773859a3dc1accf3617c30e716ed480752eff2b4bd',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        controller: 'fdadmin/scheduled_jobs',
        action: 'execute_timer_workflow',
        scheduled_job: {},
        acts_as_tenant: true,
        portal_id: nil
      }
      Workflow::ScheduleEventExecution.new.perform(worker_args)
      task.reload
      expect(task.status).to eql(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open])
      expect(task.closed_at).to be_nil
    ensure
      task.destroy
      ticket.destroy
      workflow.destroy
    end

    it 'should resolve parent/task fields placeholders in email action node' do
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:handle_dependencies).and_return(true)
      ticket = create_ticket({subject: 'Testing Email Action Placeholder'})
      workflow_hash = {
        name: 'Send Email to Agent with resolved placeholders', description: 'placeholders action node testing',
        status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['ittask'], additional_config: {:task_parent_id => 1, 1 => {c: '1', r: '1'}, 40001 => {c: '2', r: '1'} },
        events: [{
          wf_node: 1, data: { performer: { type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}" }, events: [{ name: 'task_action', value: 'create'}]},
          flow: {1 => 40001 }, label: 'Task is created',
          nodes: [
            { wf_node: 40001, label: 'Send email to agent', data: { target: 'task', actions: [{ name: 'send_email_to_agent', email_to: '-2', email_subject: 'Testing Email Action', email_body: '<p>{{ticket.subject}}</p><p>{{ittask.title}}<br></p>\n'}]}}
          ]
        }
        ]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        task = create_task(user_id: @agent.id,
          taskable_id: ticket.id,
          taskable_type: ticket.class.name,
          title: Faker::Lorem.sentence,
          description: Faker::Lorem.paragraph,
          status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
          owner_id: @agent.id)
        task.destroy
      ensure
        ticket.destroy
        workflow.destroy
      end
    end

    it 'should update the task subject through workflow' do
      ticket = create_ticket

      workflow = create_workflow(account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ittask'],
                                 additional_config: { task_parent_id: 1 }, name: 'Update subject')

      put :event, format: :json, params: {
        id: workflow.id, wf_node: 1, label: 'Task updated trigger', c: 1, r: 1,
        token: workflow.updated_at.to_i,
        data: { events: [{ name: 'task_action', value: 'update' }] }.to_json
      }

      # Event updates workflow.updated_at; node must use a fresh token (validate_request compares to DB).
      workflow.reload

      put :node, format: :json, params: {
        id: workflow.id, token: workflow.updated_at.to_i, label: 'Update subject',
        wf_node: 40001, stage_id: 1, prev_node: { id: 1 },
        data: action_hash(40001, 'task', 'set subject', 'subject', 'Task subject Updated from task update')[:data].to_json,
        c: 2, r: 1
      }

      put :activate_deactivate, params: { wf_base: { status: Workflow::STATES[:active] }, id: workflow.id }

      task = create_ticket_task(ticket_id: ticket.id, subject: 'Old Subject', skip_validation: true)

      Sidekiq::Testing.inline! do
        @agent.make_current
        Task::TaskActionService.call(item: task, task_params: { description: 'Trigger subject update' },
                                     parent_obj: ticket, action: :update, skip_validation: true)
      end

      task.reload
      expect(task.subject).to eq('Task subject Updated from task update')
    end

    it 'should update the task status through workflow' do
      ticket = create_ticket

      workflow = create_workflow(account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ittask'],
                                 additional_config: { task_parent_id: 1 }, name: 'Update status')

      put :event, format: :json, params: {
        id: workflow.id, wf_node: 1, label: 'Task updated trigger', c: 1, r: 1,
        token: workflow.updated_at.to_i,
        data: { events: [{ name: 'task_action', value: 'update' }] }.to_json
      }

      workflow.reload

      put :node, format: :json, params: {
        id: workflow.id, token: workflow.updated_at.to_i, label: 'Update status',
        wf_node: 40001, stage_id: 1, prev_node: { id: 1 },
        data: action_hash(40001, 'task', 'set status', 'status', Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed])[:data].to_json,
        c: 2, r: 1
      }

      put :activate_deactivate, params: { wf_base: { status: Workflow::STATES[:active] }, id: workflow.id }

      task = create_ticket_task(ticket_id: ticket.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], skip_validation: true)

      Sidekiq::Testing.inline! do
        Task::TaskActionService.call(item: task, task_params: { description: 'Trigger status update' },
                                     parent_obj: ticket, action: :update, skip_validation: true)
      end

      task.reload
      expect(task.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed])
    end

    it 'should render reader preview results' do
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ittask'], additional_config: { task_parent_id: 1 } })
      args = { all: {'0' => { name: 'name', operator: 'is', value: 'Test'} },
               evaluate_on: 'task_fields', order_by: 'DESC', sort_by:'updated_at',
               evaluate_type: 'assets',
               id: workflow.id
             }
      post :reader_preview, format: :json, params: args
      expect(response).to have_http_status(:success)
      expect(JSON.parse(response.body)['data']).to be_eql({})
    end

    it 'should create special node' do
      allow_any_instance_of(Workflow::ControllerMethods).to receive(:create_special_node).and_return(true)
      result = controller.safe_send(:create_special_node)
      expect(result).to be_eql(true)
    end
  end

  it 'should list send_email_to_group in actions if quick_win flag enabled' do
    allow(Object).to receive(:task_parent_id).and_return(1)
    obj = Object.new.extend(Va::WfAutomationDefinition)
    result = obj.safe_send(:send_email_to_group)
    expect(result.present?).to be_eql(true)
  end

  context 'Task custom status' do

    before(:each) do
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:remove_schedule).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:handle_dependencies).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:remove_kairos_schedule).and_return(true)

      # ItTask#set_base_values can clear owner_id when the assignee is a business agent; that skips workflow.
      allow(@agent).to receive(:business_agent?).and_return(false)

      @account.workflows.destroy_all
    end

    before_all do
      task_form_setup
      @account.reload
      new_custom_statuses = [{ id: 11, value: 'Ola enabled status', position: 4, custom: true, editable: true, choice_options: { ola_timer: 'true', deleted: 'false'}},
                                 { id: 12, value: 'Ola disabled status', position: 5, custom: true, editable: true, choice_options: { ola_timer: 'false', deleted: 'false'}},
                                 { id: 13, value: 'Ola enabled deleted status', position: 6, custom: true, editable: true, choice_options: { ola_timer: 'true', deleted: 'true'}},
                                 { id: 14, value: 'Ola disabled deleted status', position: 7, custom: true, editable: true, choice_options: { ola_timer: 'false', deleted: 'true'}}]
      task_fields = @account.ticket_task_form.fields.as_json
      task_fields.detect { |field|  field['name'] == 'status' }['choices'] += new_custom_statuses
      @account.ticket_task_form.update({fields: task_fields })
      @account.clear_task_fields_from_cache(:ticket)
    end

    it 'should list task custom statuses in workflow edit' do
      @task_workflow = create_workflow({ account_id: @account.id, module_id: 6, additional_config: { task_parent_id: 1 }, name: 'Task custom statuses'})
      put :edit, params: { id: @task_workflow.id }
      expect(response.status).to be(200)
    end

    it 'should trigger workflow to update custom status when task is created' do
      ticket = create_ticket
      @workflow = create_workflow({ account_id: @account.id, module_id: 6, additional_config: { task_parent_id: 1 }, name: 'change status on task update'})
      put :event, format: :json, params: { id: @workflow.id, wf_node: 1, label: 'Task is updated', c: 1, r: 1,
                token: @workflow.updated_at.to_i, data: { events: [{ name: 'task_action', value: 'create'}] }.to_json}
      # Event updates workflow.updated_at; node must use a fresh token (validate_request compares to DB).
      @workflow.reload
      put :node, format: :json, params: { id: @workflow.id, token: @workflow.updated_at.to_i, label: 'Task is created', wf_node: 40001 , stage_id: 1, prev_node: {id: 1},
                data: action_hash(40001, 'task', 'set status', 'status', Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed])[:data].to_json, c: 2, r: 1 }
      put :activate_deactivate,  params: { wf_base: { status: Workflow::STATES[:active] }, id: @workflow.id }

      title_token = "custom-status-wf-#{SecureRandom.hex(4)}"
      desc_token = "custom-status-wf-body-#{SecureRandom.hex(4)}"
      Sidekiq::Testing.inline! do
        @agent.make_current
        task = create_task(user_id: @agent.id,
            taskable_id: ticket.id,
            taskable_type: ticket.class.name,
            title: title_token,
            description: desc_token,
            status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
            owner_id: @agent.id)
        expect(task.reload.status).to eql(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed])
      end
    end

    it 'should skip action execution for soft deleted status node during workflow execution' do
      ticket = create_ticket
      group = create_group_with_agents(@account, { agent_list: [@agent.id] })
      @workflow = create_workflow({ account_id: @account.id, module_id: 6, additional_config: { task_parent_id: 1 }, name: 'change group on task status update'})
      put :event, format: :json, params: { id: @workflow.id, wf_node: 1, label: 'Task is updated_at', c: 1, r: 1,
                token: @workflow.updated_at.to_i, data: { events: [{ name: 'group_id', from: '', to: '--' }] }.to_json}
      @workflow.reload
      put :node, format: :json, params: { id: @workflow.id, token: @workflow.updated_at.to_i, label: 'Task is updated', wf_node: 40001 , stage_id: 1, prev_node: {id: 1},
                data: action_hash(40001, 'task', 'set status', 'status', 13)[:data].to_json, c: 2, r: 1 }
      put :activate_deactivate,  params: { wf_base: { status: Workflow::STATES[:active] }, id: @workflow.id }

      task = create_task(user_id: @agent.id,
               taskable_id: ticket.id,
               taskable_type: ticket.class.name,
               title: "soft-deleted-node-#{SecureRandom.hex(4)}",
               description: "soft-deleted-body-#{SecureRandom.hex(4)}",
               status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
               notify_before: 0)

      Sidekiq::Testing.inline! do
        expect(task.group_id).to be_eql(nil)
        task.group_id = group.id
        task.save!
      end
      expect(task.reload.status).to eql(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open])
      task.destroy
      ticket.destroy
    end
  end

  context 'validate filter condition for associated d42 entities' do

    before(:each) do
      Account.current.enable_itam_powered_from_device42!
    end

    it "should trigger workflow when ticket's d42 associated asset condition matches" do
      allow_any_instance_of(Helpdesk::Ticket).to receive(:config_item_details).and_return(Itam::Cmdb::AssociatedInventoryAndServicesCentralFieldsService::CI_CENTRAL_FIELDS.index_with { [] })
      ticket = create_ticket
      ticket.update({'device42_cmdb_requests_attributes' => {'asset_ids' => [3, 4] }})
      workflow_hash = {
        name: 'Test task is create1', description: Faker::Lorem.sentence,
        status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['ittask'], additional_config: {:task_parent_id => Va::TaskWfAutomationDefinition::TASK_PARENT_INVERTED[:ticket], 1 => {c: '1', r: '1'}, 2000 => {c: '2', r: '1'},  40001 => {c: '3', r: '1'} },
        events: [{
                   wf_node: 1, data: { performer: { type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}" }, events: [{ name: 'task_action', value: 'create'}]},
                   flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'Task is created',
                   nodes: [
                     filter_hash(20001, :any, 'ticket', 'associated_d42_asset_ids', 'includes_any', %(3 4), 'Associated Inventory assets'),
                     { wf_node: 40001, label: 'set status as completed', data: { target: 'task', actions: [{ name: 'status', value: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]}]}}
                   ]
                 }
        ]
      }
      workflow = create_consolidated_workflow(workflow_hash)

      Sidekiq::Testing.inline! do
        @task = create_task(user_id: @agent.id,
                         taskable_id: ticket.id,
                         taskable_type: ticket.class.name,
                         title: Faker::Lorem.sentence,
                         description: Faker::Lorem.paragraph,
                         status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
                         owner_id: @agent.id)
      end

      expect(@task.reload.status).to be_eql(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed])
    ensure
      workflow&.destroy
    end

    it "should trigger workflow when problem's d42 associated devices condition matches" do
      problem = create_problem
      problem.update({'device42_cmdb_requests_attributes' => {'device_ids' => [3, 4] }})
      workflow_hash = {
        name: 'Test task is create2', description: Faker::Lorem.sentence,
        status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['ittask'], additional_config: {:task_parent_id => Va::TaskWfAutomationDefinition::TASK_PARENT_INVERTED[:problem], 1 => {c: '1', r: '1'}, 2000 => {c: '2', r: '1'},  40001 => {c: '3', r: '1'} },
        events: [{
                   wf_node: 1, data: { performer: { type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}" }, events: [{ name: 'task_action', value: 'create'}]},
                   flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'Task is created',
                   nodes: [
                     filter_hash(20001, :any, 'problem', 'associated_d42_device_ids', 'does_not_include', %(1 2), 'Associated Inventory Devices'),
                     { wf_node: 40001, label: 'set status as completed', data: { target: 'task', actions: [{ name: 'status', value: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]}]}}
                   ]
                 }
        ]
      }
      workflow = create_consolidated_workflow(workflow_hash)

      Sidekiq::Testing.inline! do
        @task = create_task(user_id: @agent.id,
                         taskable_id: problem.id,
                         taskable_type: problem.class.name,
                         title: Faker::Lorem.sentence,
                         description: Faker::Lorem.paragraph,
                         status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
                         owner_id: @agent.id)
      end

      expect(@task.reload.status).to be_eql(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed])
    ensure
      workflow&.destroy
    end

    it "should trigger workflow when change's d42 associated devices condition matches" do
      allow_any_instance_of(Itil::Change).to receive(:config_item_details).and_return(Itam::Cmdb::AssociatedInventoryAndServicesCentralFieldsService::CI_CENTRAL_FIELDS.index_with { [] })
      change = create_change
      change.update({'device42_cmdb_requests_attributes' => {'resource_ids' => [3, 4] }})
      workflow_hash = {
        name: 'Test task is create3', description: Faker::Lorem.sentence,
        status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['ittask'], additional_config: {:task_parent_id => Va::TaskWfAutomationDefinition::TASK_PARENT_INVERTED[:change], 1 => {c: '1', r: '1'}, 2000 => {c: '2', r: '1'},  40001 => {c: '3', r: '1'} },
        events: [{
                   wf_node: 1, data: { performer: { type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}" }, events: [{ name: 'task_action', value: 'create'}]},
                   flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'Task is created',
                   nodes: [
                     filter_hash(20001, :any, 'change', 'associated_d42_resource_ids', 'is_not_empty', nil, 'Associated Inventory Resources'),
                     { wf_node: 40001, label: 'set status as completed', data: { target: 'task', actions: [{ name: 'status', value: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]}]}}
                   ]
                 }
        ]
      }
      workflow = create_consolidated_workflow(workflow_hash)

      Sidekiq::Testing.inline! do
        @task = create_task(user_id: @agent.id,
                         taskable_id: change.id,
                         taskable_type: change.class.name,
                         title: Faker::Lorem.sentence,
                         description: Faker::Lorem.paragraph,
                         status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
                         owner_id: @agent.id)
      end

      expect(@task.reload.status).to be_eql(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed])
    ensure
      workflow&.destroy
    end

    it "should trigger workflow when release's d42 associated business_service condition matches" do
      release = create_release
      release.update({'device42_cmdb_requests_attributes' => {'resource' => [3, 4] }})
      workflow_hash = {
        name: 'Test task is create4', description: Faker::Lorem.sentence,
        status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['ittask'], additional_config: {:task_parent_id => Va::TaskWfAutomationDefinition::TASK_PARENT_INVERTED[:release], 1 => {c: '1', r: '1'}, 2000 => {c: '2', r: '1'},  40001 => {c: '3', r: '1'} },
        events: [{
                   wf_node: 1, data: { performer: { type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}" }, events: [{ name: 'task_action', value: 'create'}]},
                   flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'Task is created',
                   nodes: [
                     filter_hash(20001, :any, 'release', 'associated_d42_business_service_ids', 'is_empty', nil, 'Associated Inventory business_service'),
                     { wf_node: 40001, label: 'set status as completed', data: { target: 'task', actions: [{ name: 'status', value: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]}]}}
                   ]
                 }
        ]
      }
      workflow = create_consolidated_workflow(workflow_hash)

      Sidekiq::Testing.inline! do
        @task = create_task(user_id: @agent.id,
                         taskable_id: release.id,
                         taskable_type: release.class.name,
                         title: Faker::Lorem.sentence,
                         description: Faker::Lorem.paragraph,
                         status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
                         owner_id: @agent.id)
      end

      expect(@task.reload.status).to be_eql(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed])
    ensure
      workflow&.destroy
    end

  end

  context 'validate reader node execution' do

    let(:test_group_for_reader) { create_group(@account, workspace_id: Workspace.primary_workspace.display_id) }

    before(:each) do
      Account.current.enable_itam_powered_from_device42!
    end

    it 'should evaluate reader node for inventory devices entity' do
      problem = create_problem
      workflow_hash = {
        name: 'Test task is create1', description: Faker::Lorem.sentence,
        status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['ittask'], additional_config: {:task_parent_id => Va::TaskWfAutomationDefinition::TASK_PARENT_INVERTED[:problem], 1 => {c:'1', r:'1'}, 60001 => {c:'2', r:'1'}, 40001 => {c: '3', r: '1'} },
        events: [{
                   wf_node: 1, data: { performer: { type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}" }, events: [{ name: 'task_action', value: 'create'}]},
                   flow: {1 => 60001, 60001 => 40001}, label: 'Task is created',
                   nodes: [
                     reader_hash(60001, :all, 'inventory_resource_fields', 'inventory resource fields', 'id', 'is', '1', 'inventory_resources', '1'),
                     { wf_node: 40001, label: 'set group', data: { target: 'task', actions: [{ name: 'group_id', value: 'group_id', parent_type: 'reader', parent_value: '60001' }]}}
                   ]
                 }
        ]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      allow_any_instance_of(Va::ReaderNode).to receive(:context_data).and_return({})
      stub_reader_response('Itam::Services::Cmdb::ResourcesReader', stubbed_inventory_resources_reader_response({name: 'test resource 1', group_id: test_group_for_reader.id}))
      stub_fields_response('resource', stubbed_resource_fields_from_itam)

      Sidekiq::Testing.inline! do
        @task = create_task(user_id: @agent.id,
                         taskable_id: problem.id,
                         taskable_type: problem.class.name,
                         title: Faker::Lorem.sentence,
                         description: Faker::Lorem.paragraph,
                         status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
                         owner_id: @agent.id)
      end

      expect(@task.reload.group_id).to be_eql(test_group_for_reader.id)
    ensure
      @task&.destroy
      problem&.destroy
      workflow&.destroy
    end

    it 'should evaluate reader node when no data is returned inventory resources entity' do
      release = create_release
      workflow_hash = {
        name: 'Test task is create2', description: Faker::Lorem.sentence,
        status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['ittask'], additional_config: {:task_parent_id => Va::TaskWfAutomationDefinition::TASK_PARENT_INVERTED[:release], 1 => {c:'1', r:'1'}, 60001 => {c:'2', r:'1'}, 40001 => {c: '3', r: '1'} },
        events: [{
                   wf_node: 1, data: { performer: { type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}" }, events: [{ name: 'task_action', value: 'create'}]},
                   flow: { 1 => 60001, 60001 => 40001 }, label: 'Task is created',
                   nodes: [
                     reader_hash(60001, :all, 'inventory_resource_fields', 'inventory resource fields', 'id', 'is', '1', 'inventory_resources', '1'),
                     { wf_node: 40001, label: 'set group', data: { target: 'task', actions: [{ name: 'group_id', value: 'group_id', parent_type: 'reader', parent_value: '60001' }]}}
                   ]
                 }
        ]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      allow_any_instance_of(Va::ReaderNode).to receive(:context_data).and_return({})
      stub_reader_response('Itam::Services::Cmdb::ResourcesReader', { resource: [] })
      stub_fields_response('resource', stubbed_resource_fields_from_itam)

      Sidekiq::Testing.inline! do
        @task = create_task(user_id: @agent.id,
                         taskable_id: release.id,
                         taskable_type: release.class.name,
                         title: Faker::Lorem.sentence,
                         description: Faker::Lorem.paragraph,
                         status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
                         owner_id: @agent.id)
      end

      expect(@task.reload.group_id).to be_nil
    ensure
      @task&.destroy
      release&.destroy
      workflow&.destroy
    end

  end

  context '#msp task workflow edit', account_mode: :msp do
    before do
      login_admin
    end

    it '#should list task workflow for msp account' do
      @account.features.workflow.create
      task_form_setup
      @account.reload
      @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
      workspace_form_mock = instance_double('workspace_form')
      allow_any_instance_of(Account).to receive_message_chain(:workspace_form_from_cache).and_return(workspace_form_mock)
      allow(workspace_form_mock).to receive(:active_fields).and_return([])
      task_workflow = create_workflow({ account_id: @account.id, module_id: 6, additional_config: { task_parent_id: 1 }, name: 'Task custom statuses'})
      put :edit, params: { id: task_workflow.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
      expect(response.status).to be(200)
    end
  end

  context '#msp task client field execution', account_mode: :msp do
    it '#should execute the action for task status if client field in condition node matches' do
      Account.current.features.system_trigger_workflow.create
      task_form_setup
      @account.features.workflow.create
      @account.reload
      @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current

      workflow_hash = {
        name: 'Client Field > Name validation', description: '',
        status: Workflow::STATES[:active], position: 1, module_id: 6, additional_config: { task_parent_id: 1, 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: { events: [{ name: 'task_action', value: 'create' }]},
          flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'State changed',
          nodes: [
            filter_hash(20001, :any, 'workspace', 'client_display_id', 'includes_any', [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID.to_s, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s], 'Client Name is'),
            action_hash(40001, 'task', 'set status', 'status', '2')
          ]},
        ]
      }

      create_consolidated_workflow(workflow_hash)

      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        test_ticket = create_ticket({ workspace_id: Workspace.primary_workspace_display_id })
        test_task = create_ticket_task( title: 'completed', workspace_id: Workspace.primary_workspace_display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 1, taskable_type: 'Helpdesk::Ticket', ticket_id: test_ticket.id, skip_validation: true)
        test_task.reload
        expect(test_task.status).to eq(2)
      end
    end
  end

  context 'Task Sequencing' do

    before(:each) do
      task_form_setup
      @account.reload
      @account.clear_task_fields_from_cache(:ticket)
    end

  end

  private

  def create_custom_fields
    [:bigint, :date, :decimal, :boolean].each { |type| create_custom_field(type) }
    create_custom_field(:string, { column_name: 'gf_blob01' })
    create_custom_field(:text, { column_name: 'gf_blob02' })
  end

  def task_form_setup
    Account.current.ticket_task_form.destroy if Account.current.ticket_task_form
    ticket_task_form = Account.current.build_ticket_task_form(name: 'Ticket Task Form'.freeze, fields: FormService::ItTaskFields.get_default_fields)
    ticket_task_form.save!
  end

  def form
    Account.current.ticket_task_form
  end

  def field_class
    Itil::ItTaskFormField
  end

end

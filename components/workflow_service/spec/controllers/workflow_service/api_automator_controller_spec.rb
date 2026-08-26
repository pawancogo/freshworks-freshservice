# frozen_string_literal: true
require_relative '../../spec_helper'
require 'spec_helper'

RSpec.describe WorkflowService::ApiAutomatorController do
  routes { WorkflowService::Engine.routes }
  include ::WorkspaceHelper
  include WorkflowsHelper
  include Ticket::TicketsHelper

  attr_accessor :account, :it_ws
  let(:current_user) { account.agents.first.user }

  before { setup }

  def setup
    super
    @account = Account.fetch_by_id(@account.id).make_current
    @account.features.workflow.create
    @it_ws = Workspace.primary_workspace
    allow(User).to receive(:current).and_return(current_user)
  end

  context 'Pagination List Cases' do
    before_all do
      account.workflows.destroy_all
      seed_workflows # Populate Ticket workflows for Local Workspace
      seed_workflows(
        count: 10,
        status: Workflow::STATES[:inactive],
        module_id: Workflow::WF_MODULES_LIST['change'],
        populate_child_workflows: false) # Populate Change workflows for Local Workspace
      seed_workflows(
        count: 10,
        status: Workflow::STATES[:active],
        module_id: Workflow::WF_MODULES_LIST['change'],
        populate_child_workflows: false) # Populate Change workflows for Local Workspace

      account.global_workspace_from_cache.make_current
      seed_workflows(count: 10, populate_child_workflows: false) # Populate Ticket workflows for Global Workspace
    end

    it 'should fetch the local workflows with global workflows count - INDEX' do
      it_ws.make_current
      get :index, format: 'json', params: controller_params(workspace_id: Workspace.current.display_id, module_id: Workflow::WF_MODULES_LIST['ticket'], workflow_type: 'event')[:params]
      expect(response).to be_successful
      json_response = JSON response.body, symbolize_names: true
      expect(json_response[:workflows].size).to eq(30)
      expect(json_response[:meta][:total_entries].to_i).to eq(40)
      expect(json_response[:meta][:total_global_workflow_entries].to_i).to eq(10)
    end

    it 'should fetch the global workflows - INDEX' do
      account.global_workspace_from_cache.make_current
      get :index, format: 'json', params: controller_params(workspace_id: Workspace.current.display_id, module_id: Workflow::WF_MODULES_LIST['ticket'])[:params]
      expect(response).to be_successful
      json_response = JSON response.body, symbolize_names: true
      expect(json_response[:workflows].size).to eq(10)
      expect(json_response[:meta][:total_entries].to_i).to eq(10)
    end

    it 'should fetch the local scheduled workflows with global workflows count - INDEX' do
      it_ws.make_current
      get :index, format: 'json', params: controller_params(workspace_id: Workspace.current.display_id, module_id: Workflow::WF_MODULES_LIST['ticket'], workflow_type: 'schedule')[:params]
      expect(response).to be_successful
      json_response = JSON response.body, symbolize_names: true
      expect(json_response[:workflows].size).to eq(0)
      expect(json_response[:meta][:total_entries].to_i).to eq(0)
      expect(json_response[:meta][:total_global_workflow_entries].to_i).to eq(0)
    end

    it 'should fetch the local workflows based on filter [workflow_type, status, module_id]- FILTERED_INDEX' do
      it_ws.make_current
      filter = {
        status: [Workflow::STATES[:active], Workflow::STATES[:inactive]].join(',') ,
        workflow_type: 0,
        module_id: Workflow::WF_MODULES_LIST['change']
      }.to_json
      get :filtered_index, format: 'json', params: controller_params(workspace_id: Workspace.current.display_id, filter: filter)[:params]
      expect(response).to be_successful
      json_response = JSON response.body, symbolize_names: true
      expect(json_response[:workflows].size).to eq(20)
      expect(json_response[:workflows].select { |wf| wf[:status] == Workflow::STATES[:active] }.size).to eq(10)
      expect(json_response[:workflows].select { |wf| wf[:status] == Workflow::STATES[:inactive] }.size).to eq(10)
      expect(json_response[:workflows].select { |wf| wf[:status] == Workflow::STATES[:draft] }.size).to eq(0)
      expect(json_response[:meta][:total_entries].to_i).to eq(20)
    end

    it 'should fetch the local workflows based on search term [workflow_type, module_id, search_term]- FILTERED_INDEX' do
      it_ws.make_current
      filter = {
        workflow_type: 0,
        module_id: Workflow::WF_MODULES_LIST['change']
      }.to_json
      workflow = account.workflows.find_by(module_id: Workflow::WF_MODULES_LIST['change'], status: Workflow::STATES[:active])

      get :filtered_index, format: 'json', params: controller_params(workspace_id: Workspace.current.display_id, filter: filter, search_term: workflow.name.to_json)[:params]

      expect(response).to be_successful
      json_response = JSON response.body, symbolize_names: true
      expect(json_response[:workflows].size).to eq(1)
      expect(json_response[:meta][:total_entries].to_i).to eq(1)
    end

    it 'should raise validation error on fetching the local workflows based on filter [module_id, months_ago]- FILTERED_INDEX' do
      it_ws.make_current
      filter = {
        workflow_type: 0,
        module_id: Workflow::WF_MODULES_LIST['change'],
        created_at: { months_ago: 1 , error_key: 'invalid_key' }
      }.to_json
      get :filtered_index, format: 'json', params: controller_params(workspace_id: Workspace.current.display_id, filter: filter)[:params]
      expect(response).to be_bad_request
      json_response = JSON response.body, symbolize_names: true
      expect(json_response[:errors][0][:field]).to eq('un_permitted_params_found')
      expect(json_response[:errors][0][:message]).to eq('error_key')
      expect(json_response[:errors][0][:code]).to eq('invalid_value')
    end

    context 'Activation deactivation' do
      it 'should validate the data type in the api request - FAILURE CASE' do
        it_ws.make_current
        filter = {
          status: [Workflow::STATES[:active], Workflow::STATES[:inactive]].join(','),
          workflow_type: 0,
          module_id: Workflow::WF_MODULES_LIST['change'],
          activated_by: User.current.id,
          deactivated_by: User.current.id,
          activated_at: [time_range: '29 Dec, 2024 - 28 Jan, 2025'],
          deactivated_at: { months_ago: '2' }
        }.to_json
        get :filtered_index, format: 'json',
                             params: controller_params(workspace_id: Workspace.current.display_id, filter: filter)[:params]
        expect(response.status).to eq(400)
        json_response = JSON response.body, symbolize_names: true
        expect(json_response[:errors].detect do |err|
                 err[:field] == 'activated_at'
               end[:message]).to eq('The value provided is of type Array.It should be of type key/value pair')
        expect(json_response[:errors].detect do |err|
                 err[:field] == 'deactivated_by'
               end[:message]).to eq('The value provided is of type Integer.It should be of type String')
        expect(json_response[:errors].detect do |err|
                 err[:field] == 'activated_by'
               end[:message]).to eq('The value provided is of type Integer.It should be of type String')
      end

      it 'should validate the data type in the api request - PASSCASE' do
        it_ws.make_current
        start_date = (Time.zone.now - 1.month).to_date
        end_date = Time.zone.now.to_date

        range_format = "#{start_date.strftime('%d %b, %Y')} - #{end_date.strftime('%d %b, %Y')}"

        filter = {
          status: [Workflow::STATES[:active], Workflow::STATES[:inactive]].join(','),
          workflow_type: 0,
          module_id: Workflow::WF_MODULES_LIST['change'],
          activated_by: User.current.id.to_s,
          deactivated_by: User.current.id.to_s,
          activated_at: { time_range: range_format.to_s },
          deactivated_at: { months_ago: '2' }
        }.to_json
        get :filtered_index, format: 'json',
                             params: controller_params(workspace_id: Workspace.current.display_id, filter: filter)[:params]
        expect(response.status).to eq(200)
      end
    end
  end

  context 'update and clone endpoint cases' do
    
    before_all do
      account.workflows.destroy_all
      seed_workflows # Populate Ticket workflows for Local Workspace
      seed_workflows(
        count: 10,
        status: Workflow::STATES[:inactive],
        module_id: Workflow::WF_MODULES_LIST['change'],
        populate_child_workflows: false) # Populate Change workflows for Local Workspace
      seed_workflows(
        count: 10,
        status: Workflow::STATES[:active],
        module_id: Workflow::WF_MODULES_LIST['change'],
        populate_child_workflows: false) # Populate Change workflows for Local Workspace

      account.global_workspace_from_cache.make_current
      seed_workflows(count: 10, populate_child_workflows: false) # Populate Ticket workflows for Global Workspace
    end

    it 'should clone a workflow - CLONE' do
      it_ws.make_current
      workflow = account.workflows.find_by(module_id: Workflow::WF_MODULES_LIST['change'], status: Workflow::STATES[:active])
      post :clone, format: 'json', params: {
        id: workflow.id,
        workspace_id: Workspace.current.display_id,
        module_id: Workflow::WF_MODULES_LIST['change'],
        name: "Copy of #{workflow.name}",
        description: workflow.description
      }
      expect(response).to be_successful
      json_response = JSON response.body, symbolize_names: true
      expect(json_response[:workflow]).not_to be_nil
      expect(json_response[:workflow][:name]).to eq("Copy of #{workflow.name}")
    end

    it 'should clone a scheduled asset workflow - CLONE' do
      it_ws.make_current
      workflow_hash = {
        name: Faker::Name.name, description: 'Cloned Workflow testing',
        status: Workflow::STATES[:draft], position: 1, module_id: Workflow::WF_MODULES_LIST['configitem'], additional_config: { asset_type_id: Admin::WorkflowsHelper::ALL_ASSETS_ID, 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' } },
        workflow_type: Workflow::SCHEDULE_TYPES[:daily],
        events: [{
          wf_node: 1, data: { schedule_data: { 'timezone' => 'American Samoa', 'type' => 10001, 'hour' => 0, 'minute' => 0 } },
          workspace_id: Workspace.current.display_id,
          flow: { 1 => 40001 }, label: 'Asset Type changed',
          nodes: [{
            label: 'Set department as it', wf_node: 40001,
            data: {target: 'asset', actions: [{ name: 'department_id', value: Itil::Department.find_by(name: 'IT').id }]}
            }]
        }]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      post :clone, format: 'json', params: {
        id: workflow.id,
        workspace_id: Workspace.current.display_id,
        module_id: Workflow::WF_MODULES_LIST['configitem'],
        name: "Copy of #{workflow.name}",
        description: workflow.description,
        asset_type_id: Admin::WorkflowsHelper::ALL_ASSETS_ID
      }
      expect(response).to be_successful
      json_response = JSON response.body, symbolize_names: true
      expect(json_response[:workflow]).not_to be_nil
      expect(json_response[:workflow][:name]).to eq("Copy of #{workflow.name}")
    end

    it 'should raise error if the cloned workflow name is already exists - CLONE' do
      it_ws.make_current
      workflow = account.workflows.find_by(module_id: Workflow::WF_MODULES_LIST['change'], status: Workflow::STATES[:active])
      post :clone, format: 'json', params: {
        id: workflow.id,
        workspace_id: Workspace.current.display_id,
        module_id: Workflow::WF_MODULES_LIST['change'],
        name: workflow.name,
        description: workflow.description
      }
      expect(response).to be_bad_request
      json_response = JSON response.body, symbolize_names: true
      expect(json_response[:errors][0][:field]).to eq('workflow')
      expect(json_response[:errors][0][:message]).to eq('Name has already been taken')
      expect(json_response[:errors][0][:code]).to eq('invalid_value')
    end

    it 'should update a workflow - UPDATE' do
      it_ws.make_current
      workflow = account.workflows.find_by(module_id: Workflow::WF_MODULES_LIST['change'], status: Workflow::STATES[:active])
      put :update, format: 'json', params: {
        id: workflow.id,
        workspace_id: Workspace.current.display_id,
        module_id: Workflow::WF_MODULES_LIST['change'],
        status: Workflow::STATES[:inactive],
        token: workflow.updated_at.to_i.to_s
      }
      expect(response).to be_successful
      json_response = JSON response.body, symbolize_names: true
      expect(json_response[:workflow]).not_to be_nil
      expect(json_response[:workflow][:status]).to eql(Workflow::STATES[:inactive])
    end

    it 'should raise out of sync error if workflow is already updated - UPDATE' do
      it_ws.make_current
      workflow = account.workflows.find_by(module_id: Workflow::WF_MODULES_LIST['change'], status: Workflow::STATES[:active])
      put :update, format: 'json', params: {
        id: workflow.id,
        workspace_id: Workspace.current.display_id,
        module_id: Workflow::WF_MODULES_LIST['change'],
        status: Workflow::STATES[:inactive],
        token: (workflow.updated_at.to_i - 10).to_s
      }
      expect(response).to be_bad_request
      json_response = JSON response.body, symbolize_names: true
      expect(json_response[:errors][0][:field]).to eq('workflow')
      expect(json_response[:errors][0][:message]).to eq(I18n.t('admin.workflow.out_of_sync'))
      expect(json_response[:errors][0][:code]).to eq('invalid_value')
    end
  end

  context 'Soft deletion and restoration' do
    it 'should soft delete workflow' do
      workflow = create_test_workflow
      put :update, format: 'json', params: {
        id: workflow.id,
        workspace_id: Workspace.current.display_id,
        status: Workflow::STATES[:active],
        module_id: Workflow::WF_MODULES_LIST['ticket'],
        token: workflow.updated_at.to_i.to_s,
        deleted: true
      }
      expect(workflow.reload.deleted).to eq(true)
    ensure
      workflow.destroy
    end

    it 'should move the status to inactive while softdelete if active' do
      workflow = create_test_workflow
      expect(workflow.reload.status).to eq(Workflow::STATES[:active])

      put :update, format: 'json', params: {
        id: workflow.id,
        workspace_id: Workspace.current.display_id,
        module_id: Workflow::WF_MODULES_LIST['ticket'],
        token: workflow.updated_at.to_i.to_s,
        deleted: true
      }
      expect(workflow.reload.deleted).to eq(true)
      expect(workflow.reload.status).to eq(Workflow::STATES[:inactive])
    ensure
      workflow.destroy
    end

    it 'should remove api_name and instance configuration on soft-deleting' do
      allow_any_instance_of(Workflow::WfBase).to receive(:can_populate_configuration?).and_return(true)
      workflow = create_test_workflow
      expect(workflow.configuration.nil?).to eq(false)
      expect(workflow.api_name.nil?).to eq(false)
      put :update, format: 'json', params: {
        id: workflow.id,
        workspace_id: Workspace.current.display_id,
        module_id: Workflow::WF_MODULES_LIST['ticket'],
        token: workflow.updated_at.to_i.to_s,
        deleted: true
      }
      expect(workflow.reload.deleted).to eq(true)
      expect(workflow.configuration.nil?).to eq(true)
      expect(workflow.api_name.nil?).to eq(true)
    ensure
      workflow.destroy
    end

    it 'should clear wf_event_id in the tickets while soft-deleting' do
      workflow = create_test_workflow
      expect(workflow.reload.status).to eq(Workflow::STATES[:active])
      ticket = create_ticket
      ticket.wf_event_id = workflow.events.first.id
      ticket.save!
      expect(ticket.reload.wf_event_id).to eq(workflow.events.first.id)
      Sidekiq::Testing.inline! do
        put :update, format: 'json', params: {
          id: workflow.id,
          workspace_id: Workspace.current.display_id,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          token: workflow.updated_at.to_i.to_s,
          deleted: true
        }
      end
      expect(ticket.reload.wf_event_id).to eq(nil)
      expect(workflow.reload.deleted).to eq(true)
      expect(workflow.reload.status).to eq(Workflow::STATES[:inactive])
    ensure
      ticket.destroy
      workflow.destroy
    end

    it 'should restore the workflows' do
      workflow = create_test_workflow('inactive workflow', Workflow::STATES[:inactive])
      workflow.deleted = true
      workflow.save(validate: false)
      expect(workflow.reload.deleted).to eq(true)
      expect(workflow.reload.status).to eq(Workflow::STATES[:inactive])

      put :restore, format: 'json', params: {
        id: workflow.id,
        workspace_id: Workspace.current.display_id,
        module_id: Workflow::WF_MODULES_LIST['ticket'],
        token: workflow.updated_at.to_i.to_s,
        deleted: false
      }
      expect(response.status).to eq(200)
      expect(workflow.reload.deleted).to eq(false)
      expect(workflow.reload.status).to eq(Workflow::STATES[:inactive])
    ensure
      workflow.destroy
    end

    it 'should repopulate instance configuration and api_name on restore' do
      allow_any_instance_of(Workflow::WfBase).to receive(:can_populate_configuration?).and_return(true)
      workflow = create_test_workflow('inactive workflow', Workflow::STATES[:inactive])
      workflow.deleted = true
      workflow.api_name = nil
      workflow.save!
      expect(workflow.reload.deleted).to eq(true)
      expect(workflow.reload.status).to eq(Workflow::STATES[:inactive])
      expect(workflow.configuration.nil?).to eq(true)
      expect(workflow.api_name.nil?).to eq(true)

      Sidekiq::Testing.inline! do
        put :restore, format: 'json', params: {
          id: workflow.id,
          workspace_id: Workspace.current.display_id,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          token: workflow.updated_at.to_i.to_s,
          deleted: false
        }
      end
      expect(response.status).to eq(200)
      expect(workflow.reload.deleted).to eq(false)
      expect(workflow.configuration.nil?).to eq(false)
      expect(workflow.api_name.nil?).to eq(false)
      expect(workflow.reload.status).to eq(Workflow::STATES[:inactive])
    ensure
      workflow.destroy
    end

    it 'should validate PurgeDeletedWorkflows exception cases' do
      Account.current.workflows.destroy_all
      workflow1 = create_test_workflow('Trash workflow', Workflow::STATES[:inactive])
      workflow1.deleted = true
      workflow1.updated_at = Time.zone.today - 14.days
      workflow1.save!(validate: false)
      workflow2 = create_test_workflow('Trash workflow greater than 14 days', Workflow::STATES[:inactive])
      workflow2.updated_at = Time.zone.today - 14.days
      workflow2.deleted = true
      workflow2.save!(validate: false)

      PurgeDeletedWorkflows.process_per_tenant(Account.current, {})
      allow_any_instance_of(Workflow::WfBase).to receive(:destroy).and_raise(StandardError)
      PurgeDeletedWorkflows.process_per_tenant(Account.current, { shard_name: ShardMapping.find_by(account_id: Account.current.id).shard_name })
      allow_any_instance_of(Workflow::WfBase).to receive(:destroy).and_return(false)
      PurgeDeletedWorkflows.process_per_tenant(Account.current, { shard_name: ShardMapping.find_by(account_id: Account.current.id).shard_name })
      expect(Account.current.workflows.reload.ids.sort).to eq([workflow1.id, workflow2.id])
    ensure
      workflow1.destroy
      workflow2.destroy
    end

    it 'should validate PurgeDeletedWorkflows valid cases' do
      Account.current.workflows.destroy_all
      workflow1 = create_test_workflow('Trash workflow', Workflow::STATES[:inactive])
      workflow1.deleted = true
      workflow1.updated_at = Time.zone.today - 14.days
      workflow1.save!(validate: false)
      workflow2 = create_test_workflow('Trash workflow greater than 14 days', Workflow::STATES[:inactive])
      workflow2.updated_at = Time.zone.today - 14.days
      workflow2.deleted = true
      workflow2.save!(validate: false)

      PurgeDeletedWorkflows.process_per_tenant(Account.current, { shard_name: ShardMapping.find_by(account_id: Account.current.id).shard_name })
      expect(Account.current.workflows.reload.empty?).to eq(true)
    end
  end

  context 'referenced workflows cases' do
    let(:subflow) { create_test_subflow }
    let(:workflow_1) { create_test_workflow }
    let(:workflow_2) { create_test_workflow }
    let(:workflow_3) { create_test_workflow }

    before do
      it_ws.make_current
      Account.current.enable_er_wf_execution_job_id!
      Account.current.enable_er_subflows!
      # Configure subflow nodes in parent workflows
      configure_subflow_node(workflow_1.events.first, subflow)
      configure_subflow_node(workflow_2.events.first, subflow)
      configure_subflow_node(workflow_3.events.first, subflow)
    end

    after(:all) do
      Account.current.clear_er_wf_execution_job_id!
      Account.current.clear_er_subflows!
    end

    context 'P0 - Core functionality' do
      it 'should fetch referenced workflows for a subflow' do
        get :referenced_workflows, format: 'json', params: {
          id: subflow.id,
          workspace_id: Workspace.current.display_id,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          workflow_type: 'subflow'
        }

        expect(response).to be_successful
        json_response = JSON response.body, symbolize_names: true

        expect(json_response[:workflows]).to be_an(Array)
        expect(json_response[:workflows].size).to eq(3)
        expect(json_response[:meta][:total_entries].to_i).to eq(3)
        expect(json_response[:meta][:per_page]).to eq(30) # Default is 30, not 20
        expect(json_response[:meta][:page]).to eq(1)

        workflow_ids = json_response[:workflows].map { |wf| wf[:id] }
        expect(workflow_ids).to include(workflow_1.id, workflow_2.id, workflow_3.id)
      end

      it 'should return empty result when subflow has no references' do
        unreferenced_subflow_hash = {
          name: 'Unreferenced Subflow', description: '',
          status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['ticket'],
          workflow_type: 3,
          additional_config: { 1 => { c: '1', r: '1' }, 20_001 => { c: '2', r: '1' }, 40_001 => { c: '3', r: '1' } },
          workspace_id: Workspace.primary_workspace_display_id,
          subflow_defs: [{
            wf_node: 11002,
            flow: { 11002 => 40_003 },
            nodes: [
              { wf_node: 40_003, data: {target: 'ticket', actions: [{name: 'impact', value: 3}]}, label: 'set impact as high' }
            ]
          }]
        }
        unreferenced_subflow = create_consolidated_subflow(unreferenced_subflow_hash)

        get :referenced_workflows, format: 'json', params: {
          id: unreferenced_subflow.id,
          workspace_id: Workspace.current.display_id,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          workflow_type: 'subflow'
        }

        expect(response).to be_successful
        json_response = JSON response.body, symbolize_names: true

        expect(json_response[:workflows]).to be_an(Array)
        expect(json_response[:workflows]).to be_empty
        expect(json_response[:meta][:total_entries].to_i).to eq(0)
      end

      it 'should handle parent-child workflow subflow references correctly' do
        child_workflow = create_test_workflow('Child Workflow', Workflow::STATES[:draft])
        child_workflow.update!(parent_id: workflow_1.id)
        configure_subflow_node(child_workflow.events.first, subflow)

        get :referenced_workflows, format: 'json', params: {
          id: subflow.id,
          workspace_id: Workspace.current.display_id,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          workflow_type: 'subflow'
        }

        expect(response).to be_successful
        json_response = JSON response.body, symbolize_names: true

        expect(json_response[:workflows].size).to eq(4)
        expect(json_response[:meta][:total_entries].to_i).to eq(4)

        workflow_ids = json_response[:workflows].map { |wf| wf[:id] }
        expect(workflow_ids).to include(workflow_1.id, workflow_2.id, workflow_3.id, child_workflow.id)

        child_workflow.destroy
      end

      it 'should include child workflow when only child references the subflow' do
        child_workflow = create_test_workflow('Child Workflow', Workflow::STATES[:draft])
        parent_workflow = create_test_workflow('Parent Workflow')
        child_workflow.update!(parent_id: parent_workflow.id)
        configure_subflow_node(child_workflow.events.first, subflow)

        get :referenced_workflows, format: 'json', params: {
          id: subflow.id,
          workspace_id: Workspace.current.display_id,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          workflow_type: 'subflow'
        }

        expect(response).to be_successful
        json_response = JSON response.body, symbolize_names: true

        expect(json_response[:workflows].size).to eq(4)
        expect(json_response[:meta][:total_entries].to_i).to eq(4)

        workflow_ids = json_response[:workflows].map { |wf| wf[:id] }
        expect(workflow_ids).not_to include(parent_workflow.id)
        expect(workflow_ids).to include(child_workflow.id)
        expect(workflow_ids).to include(workflow_2.id, workflow_3.id)

        child_workflow.destroy
      end
    end

    # P1 Test Cases - Advanced Functionality
    context 'P1 - Advanced functionality' do
      it 'should support pagination' do
        additional_workflows = []
        7.times do |i|
          workflow = create_test_workflow("Workflow #{i}")
          configure_subflow_node(workflow.events.first, subflow)
          additional_workflows << workflow
        end

        # Stagger updated_at so default sort (last_updated DESC) is deterministic and pagination has no overlap
        all_workflows = [workflow_1, workflow_2, workflow_3] + additional_workflows
        i = 0
        while i < all_workflows.size
          all_workflows[i].update_column(:updated_at, (all_workflows.size - 1 - i).seconds.ago)
          i += 1
        end

        get :referenced_workflows, format: 'json', params: {
          id: subflow.id,
          workspace_id: Workspace.current.display_id,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          workflow_type: 'subflow',
          page: 2,
          per_page: 5
        }

        expect(response).to be_successful
        json_response = JSON response.body, symbolize_names: true

        expect(json_response[:workflows].size).to eq(5) # 10 total - 5 from first page
        expect(json_response[:meta][:total_entries].to_i).to eq(10)
        expect(json_response[:meta][:page]).to eq(2)
        expect(json_response[:meta][:per_page]).to eq(5)

        workflow_ids_page_2 = json_response[:workflows].map { |wf| wf[:id] }

        get :referenced_workflows, format: 'json', params: {
          id: subflow.id,
          workspace_id: Workspace.current.display_id,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          workflow_type: 'subflow',
          page: 1,
          per_page: 5
        }

        page_1_response = JSON response.body, symbolize_names: true
        workflow_ids_page_1 = page_1_response[:workflows].map { |wf| wf[:id] }

        # Verify no overlap between page 1 and page 2 results
        expect(workflow_ids_page_1 & workflow_ids_page_2).to be_empty

        additional_workflows.each(&:destroy)
      end

      it 'should support sorting by last_updated in descending order' do
        workflow_1.update_column(:updated_at, 3.days.ago)
        workflow_2.update_column(:updated_at, 2.days.ago)
        workflow_3.update_column(:updated_at, 1.day.ago)

        get :referenced_workflows, format: 'json', params: {
          id: subflow.id,
          workspace_id: Workspace.current.display_id,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          workflow_type: 'subflow',
          sort_by: 'last_updated',
          order_type: 'desc'
        }

        expect(response).to be_successful
        json_response = JSON response.body, symbolize_names: true

        workflow_ids = json_response[:workflows].map { |wf| wf[:id] }
        expect(workflow_ids).to eq([workflow_3.id, workflow_2.id, workflow_1.id])
        expect(workflow_ids.size).to eq(3)
      end

      it 'should support sorting by name in ascending order' do
        workflow_1.update_column(:name, 'Zebra Workflow')
        workflow_2.update_column(:name, 'Alpha Workflow')
        workflow_3.update_column(:name, 'Beta Workflow')

        get :referenced_workflows, format: 'json', params: {
          id: subflow.id,
          workspace_id: Workspace.current.display_id,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          workflow_type: 'subflow',
          sort_by: 'name',
          order_type: 'asc'
        }

        expect(response).to be_successful
        json_response = JSON response.body, symbolize_names: true

        workflow_names = json_response[:workflows].map { |wf| wf[:name] }
        expect(workflow_names).to eq(['Alpha Workflow', 'Beta Workflow', 'Zebra Workflow'])
      end
    end

    # Parameter Validation Test Cases
    context 'Parameter validation' do
      it 'should validate required workflow_type parameter' do
        get :referenced_workflows, format: 'json', params: {
          id: subflow.id,
          workspace_id: Workspace.current.display_id,
          module_id: Workflow::WF_MODULES_LIST['ticket']
        }

        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        json_response = JSON response.body, symbolize_names: true
        expect(json_response[:errors]).to be_present
        expect(json_response[:errors].any? { |err| err[:field] == 'workflow_type' }).to be_truthy
      end

      it 'should validate workflow_type must be subflow' do
        get :referenced_workflows, format: 'json', params: {
          id: subflow.id,
          workspace_id: Workspace.current.display_id,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          workflow_type: 'invalid_type'
        }

        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        json_response = JSON response.body, symbolize_names: true
        expect(json_response[:errors]).to be_present
        expect(json_response[:errors].any? { |err| err[:field] == 'workflow_type' }).to be_truthy
      end

      it 'should validate sort_by parameter values' do
        get :referenced_workflows, format: 'json', params: {
          id: subflow.id,
          workspace_id: Workspace.current.display_id,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          workflow_type: 'subflow',
          sort_by: 'invalid_sort_field'
        }

        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        json_response = JSON response.body, symbolize_names: true
        expect(json_response[:errors]).to be_present
        expect(json_response[:errors].any? { |err| err[:field] == 'sort_by' }).to be_truthy
      end

      it 'should validate order_type parameter values' do
        get :referenced_workflows, format: 'json', params: {
          id: subflow.id,
          workspace_id: Workspace.current.display_id,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          workflow_type: 'subflow',
          order_type: 'invalid_order'
        }

        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        json_response = JSON response.body, symbolize_names: true
        expect(json_response[:errors]).to be_present
        expect(json_response[:errors].any? { |err| err[:field] == 'order_type' }).to be_truthy
      end

      it 'should use default values when sort_by and order_type are not provided' do
        workflow_1.update_column(:updated_at, 3.days.ago)
        workflow_2.update_column(:updated_at, 2.days.ago)
        workflow_3.update_column(:updated_at, 1.day.ago)

        # Request without explicit sort_by and order_type (should use defaults)
        get :referenced_workflows, format: 'json', params: {
          id: subflow.id,
          workspace_id: Workspace.current.display_id,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          workflow_type: 'subflow'
        }

        expect(response).to be_successful
        default_response = JSON response.body, symbolize_names: true

        # Test with explicit default values
        get :referenced_workflows, format: 'json', params: {
          id: subflow.id,
          workspace_id: Workspace.current.display_id,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          workflow_type: 'subflow',
          sort_by: 'last_updated',
          order_type: 'desc'
        }

        expect(response).to be_successful
        explicit_response = JSON response.body, symbolize_names: true

        expect(default_response[:workflows]).to eq(explicit_response[:workflows])

        workflow_ids = default_response[:workflows].map { |wf| wf[:id] }
        expect(workflow_ids).to eq([workflow_3.id, workflow_2.id, workflow_1.id])

        expect(default_response[:meta][:per_page]).to eq(30)
        expect(default_response[:meta][:page]).to eq(1)
      end
    end

    # Edge Cases and Error Scenarios
    context 'Edge cases and error scenarios' do
      it 'should handle non-existent subflow id' do
        get :referenced_workflows, format: 'json', params: {
          id: 999999,
          workspace_id: Workspace.current.display_id,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          workflow_type: 'subflow'
        }

        expect(response).to have_http_status(404)
      end

      it 'should handle large page numbers gracefully' do
        get :referenced_workflows, format: 'json', params: {
          id: subflow.id,
          workspace_id: Workspace.current.display_id,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          workflow_type: 'subflow',
          page: 999999,
          per_page: 10
        }

        expect(response).to be_successful
        json_response = JSON response.body, symbolize_names: true
        expect(json_response[:workflows]).to be_empty
        expect(json_response[:meta][:total_entries].to_i).to eq(3)
      end

      it 'should handle zero per_page gracefully' do
        get :referenced_workflows, format: 'json', params: {
          id: subflow.id,
          workspace_id: Workspace.current.display_id,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          workflow_type: 'subflow',
          per_page: 0
        }

        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end
    end

    # Performance and Data Integrity
    context 'Performance and data integrity' do
      it 'should maintain data consistency when workflows are updated' do
        # Get initial results
        get :referenced_workflows, format: 'json', params: {
          id: subflow.id,
          workspace_id: Workspace.current.display_id,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          workflow_type: 'subflow'
        }

        initial_response = JSON response.body, symbolize_names: true
        expect(initial_response[:workflows].size).to eq(3)

        # Update a workflow name
        workflow_1.update!(name: 'Updated Workflow Name')

        # Get results again
        get :referenced_workflows, format: 'json', params: {
          id: subflow.id,
          workspace_id: Workspace.current.display_id,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          workflow_type: 'subflow'
        }

        updated_response = JSON response.body, symbolize_names: true
        expect(updated_response[:workflows].size).to eq(3)

        # Find the updated workflow in results
        updated_workflow = updated_response[:workflows].find { |wf| wf[:id] == workflow_1.id }
        expect(updated_workflow[:name]).to eq('Updated Workflow Name')
      end

      it 'should handle concurrent subflow node creation' do
        # Create a new workflow and configure subflow node
        new_workflow = create_test_workflow('New Workflow')
        configure_subflow_node(new_workflow.events.first, subflow)

        get :referenced_workflows, format: 'json', params: {
          id: subflow.id,
          workspace_id: Workspace.current.display_id,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          workflow_type: 'subflow'
        }

        expect(response).to be_successful
        json_response = JSON response.body, symbolize_names: true
        expect(json_response[:workflows].size).to eq(4)
        expect(json_response[:meta][:total_entries].to_i).to eq(4)

        # Verify new workflow is included
        workflow_ids = json_response[:workflows].map { |wf| wf[:id] }
        expect(workflow_ids).to include(new_workflow.id)

        # Clean up the new workflow to avoid affecting other tests
        new_workflow.destroy
      end
    end
  end

  context 'restore action before_action validations' do
    let(:deleted_subflow) { create_test_subflow('Deleted Subflow', Workflow::STATES[:inactive], 11001, 41001) }
    let(:deleted_regular_workflow) { create_test_workflow('Deleted Regular Workflow', Workflow::STATES[:inactive]) }

    before do
      it_ws.make_current
      Account.current.enable_er_wf_execution_job_id!  # Required dependency for er_subflows
      Account.current.enable_er_subflows!
      # Set up deleted workflows
      deleted_subflow.update_columns(deleted: true)
      deleted_regular_workflow.update_columns(deleted: true)
    end

    after do
      Account.current.enable_er_wf_execution_job_id!
      Account.current.enable_er_subflows!
      deleted_subflow.destroy
      deleted_regular_workflow.destroy
      Account.current.clear_er_subflows!
      Account.current.clear_er_wf_execution_job_id!
    end

    context 'sanitize_restore_params before_action' do
      context 'when er_subflows feature is disabled' do
        before do
          @deleted_subflow = create_test_subflow(Faker::Name.name, Workflow::STATES[:inactive], 11001, 41001)
          Account.current.clear_er_subflows!
        end

        it 'should not call sanitize_restore_params when feature is disabled' do
          expect(controller).not_to receive(:sanitize_restore_params)
          put :restore, format: 'json', params: {
            id: @deleted_subflow.id,
            workspace_id: Workspace.current.display_id,
            module_id: Workflow::WF_MODULES_LIST['ticket'],
            token: @deleted_subflow.updated_at.to_i.to_s,
            deleted: false
          }
          @deleted_subflow.destroy
        end
      end

      context 'when er_subflows feature is enabled' do
        context 'when restoring a subflow' do
          context 'and the subflow is inactive' do
            it 'should set status to draft in params' do
              expect(deleted_subflow.subflow?).to be_truthy
              expect(deleted_subflow.inactive?).to be_truthy

              # Mock the validation methods to focus on sanitize_restore_params
              allow(controller).to receive(:validate_subflow_restore)

              put :restore, format: 'json', params: {
                id: deleted_subflow.id,
                workspace_id: Workspace.current.display_id,
                module_id: Workflow::WF_MODULES_LIST['ticket'],
                token: deleted_subflow.updated_at.to_i.to_s,
                deleted: false
              }

              expect(response).to be_successful
              expect(deleted_subflow.reload.status).to eq(Workflow::STATES[:draft])
            end
          end

          context 'and the subflow is active' do
            let(:active_deleted_subflow) { create_test_subflow('Active Deleted Subflow', Workflow::STATES[:active], 11004, 41004) }

            before do
              active_deleted_subflow.update_columns(deleted: true)
            end

            after do
              active_deleted_subflow.destroy
            end

            it 'should not change status when subflow is active' do
              expect(active_deleted_subflow.subflow?).to be_truthy
              expect(active_deleted_subflow.active?).to be_truthy

              # Mock the validation methods to focus on sanitize_restore_params
              allow(controller).to receive(:validate_subflow_restore)

              put :restore, format: 'json', params: {
                id: active_deleted_subflow.id,
                workspace_id: Workspace.current.display_id,
                module_id: Workflow::WF_MODULES_LIST['ticket'],
                token: active_deleted_subflow.updated_at.to_i.to_s,
                deleted: false
              }

              expect(response).to be_successful
              expect(active_deleted_subflow.reload.status).to eq(Workflow::STATES[:active])
            end
          end

          context 'and the subflow is in draft state' do
            let(:draft_deleted_subflow) { create_test_subflow('Draft Deleted Subflow', Workflow::STATES[:draft], 11005, 41005) }

            before do
              draft_deleted_subflow.update_columns(deleted: true)
            end

            after do
              draft_deleted_subflow.destroy
            end

            it 'should not change status when subflow is already draft' do
              expect(draft_deleted_subflow.subflow?).to be_truthy
              expect(draft_deleted_subflow.draft?).to be_truthy

              # Mock the validation methods to focus on sanitize_restore_params
              allow(controller).to receive(:validate_subflow_restore)

              put :restore, format: 'json', params: {
                id: draft_deleted_subflow.id,
                workspace_id: Workspace.current.display_id,
                module_id: Workflow::WF_MODULES_LIST['ticket'],
                token: draft_deleted_subflow.updated_at.to_i.to_s,
                deleted: false
              }

              expect(response).to be_successful
              expect(draft_deleted_subflow.reload.status).to eq(Workflow::STATES[:draft])
            end
          end
        end

        context 'when restoring a regular workflow (not subflow)' do
          it 'should not modify status for regular workflows' do
            expect(deleted_regular_workflow.subflow?).to be_falsey
            original_status = deleted_regular_workflow.status

            put :restore, format: 'json', params: {
              id: deleted_regular_workflow.id,
              workspace_id: Workspace.current.display_id,
              module_id: Workflow::WF_MODULES_LIST['ticket'],
              token: deleted_regular_workflow.updated_at.to_i.to_s,
              deleted: false
            }

            expect(response).to be_successful
            expect(deleted_regular_workflow.reload.status).to eq(original_status)
          end
        end
      end
    end

    context 'validate_subflow_restore before_action' do
      let(:existing_draft_subflow) { create_test_subflow('Conflicting Subflow', Workflow::STATES[:draft], 11002, 41002) }

      before do
        existing_draft_subflow # Create the conflicting subflow
      end

      after do
        existing_draft_subflow.destroy
      end

      context 'when er_subflows feature is disabled' do
        before { Account.current.clear_er_subflows! }

        it 'should not call validate_subflow_restore when feature is disabled' do
          expect(controller).not_to receive(:validate_subflow_restore)
          put :restore, format: 'json', params: {
            id: deleted_subflow.id,
            workspace_id: Workspace.current.display_id,
            module_id: Workflow::WF_MODULES_LIST['ticket'],
            token: deleted_subflow.updated_at.to_i.to_s,
            deleted: false
          }
        end
      end

      context 'when er_subflows feature is enabled' do
        context 'when restoring a subflow with no name conflicts' do
          it 'should allow restoration when no conflicts exist' do
            # Ensure no name conflict
            expect(deleted_subflow.name).not_to eq(existing_draft_subflow.name)

            put :restore, format: 'json', params: {
              id: deleted_subflow.id,
              workspace_id: Workspace.current.display_id,
              module_id: Workflow::WF_MODULES_LIST['ticket'],
              token: deleted_subflow.updated_at.to_i.to_s,
              deleted: false
            }

            expect(response).to be_successful
            expect(deleted_subflow.reload.deleted).to be_falsey
          end
        end

        context 'when restoring a subflow with name conflicts' do
          let(:conflicting_deleted_subflow) { create_test_subflow(existing_draft_subflow.name, Workflow::STATES[:inactive], 11003, 41003) }

          before do
            conflicting_deleted_subflow.update_columns(deleted: true)
          end

          after do
            conflicting_deleted_subflow.destroy
          end

          it 'should prevent restoration when draft subflow with same name exists' do
            # Mock the helper method to simulate name conflict
            allow_any_instance_of(Admin::WorkflowsHelper).to receive(:get_restore_error_message)
              .with(conflicting_deleted_subflow)
              .and_return(I18n.t('activerecord.errors.models.workflow/wf_base.attributes.name.already_exist'))

            put :restore, format: 'json', params: {
              id: conflicting_deleted_subflow.id,
              workspace_id: Workspace.current.display_id,
              module_id: Workflow::WF_MODULES_LIST['ticket'],
              token: conflicting_deleted_subflow.updated_at.to_i.to_s,
              deleted: false
            }

            expect(response).to be_bad_request
            json_response = JSON response.body, symbolize_names: true
            expect(json_response[:errors]).to be_present
            expect(json_response[:errors].first[:field]).to eq('subflow_restore')
            expect(json_response[:errors].first[:message]).to eq('A subflow with the same name already exists in the Draft state. Rename this subflow and try restoring again.')
            expect(conflicting_deleted_subflow.reload.deleted).to be_truthy
          end
        end

        context 'when restoring a regular workflow (not subflow)' do
          it 'should not apply subflow validation to regular workflows' do
            # Verify validation is bypassed for non-subflows
            expect(deleted_regular_workflow.subflow?).to be_falsey

            put :restore, format: 'json', params: {
              id: deleted_regular_workflow.id,
              workspace_id: Workspace.current.display_id,
              module_id: Workflow::WF_MODULES_LIST['ticket'],
              token: deleted_regular_workflow.updated_at.to_i.to_s,
              deleted: false
            }

            expect(response).to be_successful
            expect(deleted_regular_workflow.reload.deleted).to be_falsey
          end
        end

        context 'when restoring an active subflow' do
          let(:active_deleted_subflow) { create_test_subflow('Active Deleted Subflow', Workflow::STATES[:active], 11006, 41006) }

          before do
            active_deleted_subflow.update_columns(deleted: true)
          end

          after do
            active_deleted_subflow.destroy
          end

          it 'should not apply validation to active subflows' do
            # Active subflows should not go through the validation since it only applies to inactive subflows
            expect(active_deleted_subflow.subflow?).to be_truthy
            expect(active_deleted_subflow.active?).to be_truthy

            put :restore, format: 'json', params: {
              id: active_deleted_subflow.id,
              workspace_id: Workspace.current.display_id,
              module_id: Workflow::WF_MODULES_LIST['ticket'],
              token: active_deleted_subflow.updated_at.to_i.to_s,
              deleted: false
            }

            expect(response).to be_successful
            expect(active_deleted_subflow.reload.deleted).to be_falsey
          end
        end

        context 'when validation fails for multiple subflows' do
          let(:conflicting_subflow_1) { create_test_subflow('Conflict 1', Workflow::STATES[:inactive], 11007, 41007) }
          let(:conflicting_subflow_2) { create_test_subflow('Conflict 2', Workflow::STATES[:inactive], 11008, 41008) }
          let(:existing_draft_1) { create_test_subflow('Conflict 1', Workflow::STATES[:draft], 11009, 41009) }
          let(:existing_draft_2) { create_test_subflow('Conflict 2', Workflow::STATES[:draft], 11010, 41010) }

          before do
            existing_draft_1
            existing_draft_2
            conflicting_subflow_1.update_columns(deleted: true)
            conflicting_subflow_2.update_columns(deleted: true)

            # Mock the helper method to return errors for both
            allow_any_instance_of(Admin::WorkflowsHelper).to receive(:get_restore_error_message)
              .and_return(I18n.t('activerecord.errors.models.workflow/wf_base.attributes.name.already_exist'))
          end

          after do
            [conflicting_subflow_1, conflicting_subflow_2, existing_draft_1, existing_draft_2].each(&:destroy)
          end

          it 'should handle multiple validation errors correctly' do
            # Test bulk restore endpoint with multiple conflicting subflows
            put :bulk_restore, format: 'json', params: {
              workspace_id: Workspace.current.display_id,
              module_id: Workflow::WF_MODULES_LIST['ticket'],
              workflows: [conflicting_subflow_1.id, conflicting_subflow_2.id]
            }

            expect(response).to be_bad_request
            json_response = JSON response.body, symbolize_names: true
            expect(json_response[:errors]).to be_present
            expect(json_response[:errors].first[:field]).to eq('subflow_restore')
            expect(json_response[:errors].first[:message]).to eq('At least 1 other subflow already exists with the same name in the Draft state. Rename those subflows and try restoring again.')
          end
        end
      end
    end

    context 'integration tests for both before_actions' do
      context 'when both before_actions are triggered' do
        it 'should execute sanitize_restore_params after validate_subflow_restore passes' do
          # This tests the order and integration of both before actions
          expect(deleted_subflow.subflow?).to be_truthy
          expect(deleted_subflow.inactive?).to be_truthy

          put :restore, format: 'json', params: {
            id: deleted_subflow.id,
            workspace_id: Workspace.current.display_id,
            module_id: Workflow::WF_MODULES_LIST['ticket'],
            token: deleted_subflow.updated_at.to_i.to_s,
            deleted: false
          }

          expect(response).to be_successful
          reloaded_subflow = deleted_subflow.reload
          expect(reloaded_subflow.deleted).to be_falsey
          expect(reloaded_subflow.status).to eq(Workflow::STATES[:draft])
        end

        it 'should not execute sanitize_restore_params when validate_subflow_restore fails' do
          # Ensure the deleted_subflow is inactive for validation to apply
          expect(deleted_subflow.inactive?).to be_truthy
          expect(deleted_subflow.subflow?).to be_truthy

          # Create a real ActiveModel::Errors object for proper error handling
          temp_model = Class.new do
            include ActiveModel::Model
            include ActiveModel::Validations
          end
          temp_instance = temp_model.new
          temp_instance.errors.add(:subflow_restore, 'A subflow with the same name already exists in the Draft state. Rename this subflow and try restoring again.')

          # Mock the SubflowRestoreValidation to fail
          allow_any_instance_of(WorkflowService::SubflowRestoreValidation).to receive(:valid?).and_return(false)
          allow_any_instance_of(WorkflowService::SubflowRestoreValidation).to receive(:errors).and_return(temp_instance.errors)

          put :restore, format: 'json', params: {
            id: deleted_subflow.id,
            workspace_id: Workspace.current.display_id,
            module_id: Workflow::WF_MODULES_LIST['ticket'],
            token: deleted_subflow.updated_at.to_i.to_s,
            deleted: false
          }

          expect(response).to be_bad_request
          reloaded_subflow = deleted_subflow.reload
          expect(reloaded_subflow.deleted).to be_truthy # Should remain deleted
          expect(reloaded_subflow.status).to eq(Workflow::STATES[:inactive]) # Status should not be changed
        end
      end
    end
  end

  context 'update action validate_subflow_delete before_action' do
    let(:subflow_to_delete) { create_test_subflow('Subflow to Delete', Workflow::STATES[:active], 12001, 42001) }
    let(:regular_workflow_to_delete) { create_test_workflow('Regular Workflow to Delete', Workflow::STATES[:active]) }
    let(:parent_workflow_1) { create_test_workflow('Parent Workflow 1', Workflow::STATES[:active]) }
    let(:parent_workflow_2) { create_test_workflow('Parent Workflow 2', Workflow::STATES[:active]) }
    let(:archived_parent_workflow) { create_test_workflow('Archived Parent Workflow', Workflow::STATES[:archive]) }

    before do
      it_ws.make_current
      Account.current.enable_er_wf_execution_job_id!  # Required dependency for er_subflows
      Account.current.enable_er_subflows!
      @subflow_to_delete = create_test_subflow(Faker::Name.name, Workflow::STATES[:active], 12001, 42001)
    end

    after do
      Account.current.enable_er_wf_execution_job_id!
      Account.current.enable_er_subflows!
      [subflow_to_delete, regular_workflow_to_delete, parent_workflow_1, parent_workflow_2, archived_parent_workflow].each(&:destroy)
      Account.current.clear_er_subflows!
      Account.current.clear_er_wf_execution_job_id!
    end

    context 'when er_subflows feature is disabled' do
      before do
        Account.current.clear_er_subflows!
      end

      it 'should not call validate_subflow_delete when feature is disabled' do
        expect(controller).not_to receive(:validate_subflow_delete)
        put :update, format: 'json', params: {
          id: @subflow_to_delete.id,
          workspace_id: Workspace.current.display_id,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          token: @subflow_to_delete.updated_at.to_i.to_s,
          deleted: true
        }
        @subflow_to_delete.destroy
      end
    end

    context 'when er_subflows feature is enabled' do
      context 'when params[:deleted] is not true' do
        it 'should not call validate_subflow_delete when not deleting' do
          expect(controller).not_to receive(:validate_subflow_delete)
          put :update, format: 'json', params: {
            id: subflow_to_delete.id,
            workspace_id: Workspace.current.display_id,
            module_id: Workflow::WF_MODULES_LIST['ticket'],
            token: subflow_to_delete.updated_at.to_i.to_s,
            name: 'Updated Name'
          }
        end
      end

      context 'when deleting a regular workflow (not subflow)' do
        it 'should allow deletion without dependency check' do
          expect(regular_workflow_to_delete.workflow_type).not_to eq(3) # Not a subflow

          put :update, format: 'json', params: {
            id: regular_workflow_to_delete.id,
            workspace_id: Workspace.current.display_id,
            module_id: Workflow::WF_MODULES_LIST['ticket'],
            token: regular_workflow_to_delete.updated_at.to_i.to_s,
            deleted: true
          }

          expect(response).to be_successful
          expect(regular_workflow_to_delete.reload.deleted).to be_truthy
        end
      end

      context 'when deleting a subflow' do
        context 'with no referencing workflows' do
          it 'should allow deletion when no workflows reference the subflow' do
            expect(subflow_to_delete.workflow_type).to eq(3) # Is a subflow

            put :update, format: 'json', params: {
              id: subflow_to_delete.id,
              workspace_id: Workspace.current.display_id,
              module_id: Workflow::WF_MODULES_LIST['ticket'],
              token: subflow_to_delete.updated_at.to_i.to_s,
              deleted: true
            }

            expect(response).to be_successful
            expect(subflow_to_delete.reload.deleted).to be_truthy
          end
        end

        context 'with referencing workflows' do
          before do
            # Create references from parent workflows to the subflow
            configure_subflow_node(parent_workflow_1.events.first, subflow_to_delete)
            configure_subflow_node(parent_workflow_2.events.first, subflow_to_delete)
          end

          it 'should prevent deletion when active workflows reference the subflow' do
            expect(subflow_to_delete.workflow_type).to eq(3) # Is a subflow

            put :update, format: 'json', params: {
              id: subflow_to_delete.id,
              workspace_id: Workspace.current.display_id,
              module_id: Workflow::WF_MODULES_LIST['ticket'],
              token: subflow_to_delete.updated_at.to_i.to_s,
              deleted: true
            }

            expect(response).to have_http_status(409)
            json_response = JSON response.body, symbolize_names: true
            expect(json_response[:code]).to eq('dependency_not_cleared')
            expect(subflow_to_delete.reload.deleted).to be_falsey
          end

          it 'should provide correct error details when dependencies exist' do
            put :update, format: 'json', params: {
              id: subflow_to_delete.id,
              workspace_id: Workspace.current.display_id,
              module_id: Workflow::WF_MODULES_LIST['ticket'],
              token: subflow_to_delete.updated_at.to_i.to_s,
              deleted: true
            }

            expect(response).to have_http_status(409)
            expect(response.body).to include('dependency_not_cleared')
          end
        end

        context 'with only archived referencing workflows' do
          before do
            # Create reference from archived workflow to the subflow
            configure_subflow_node(archived_parent_workflow.events.first, subflow_to_delete)
          end

          it 'should allow deletion when only archived workflows reference the subflow' do
            expect(archived_parent_workflow.status).to eq(Workflow::STATES[:archive])

            put :update, format: 'json', params: {
              id: subflow_to_delete.id,
              workspace_id: Workspace.current.display_id,
              module_id: Workflow::WF_MODULES_LIST['ticket'],
              token: subflow_to_delete.updated_at.to_i.to_s,
              deleted: true
            }

            expect(response).to be_successful
            expect(subflow_to_delete.reload.deleted).to be_truthy
          end
        end

        context 'with mixed active and archived referencing workflows' do
          before do
            # Create references from both active and archived workflows
            configure_subflow_node(parent_workflow_1.events.first, subflow_to_delete)
            configure_subflow_node(archived_parent_workflow.events.first, subflow_to_delete)
          end

          it 'should prevent deletion when any active workflow references the subflow' do
            put :update, format: 'json', params: {
              id: subflow_to_delete.id,
              workspace_id: Workspace.current.display_id,
              module_id: Workflow::WF_MODULES_LIST['ticket'],
              token: subflow_to_delete.updated_at.to_i.to_s,
              deleted: true
            }

            expect(response).to have_http_status(409)
            expect(subflow_to_delete.reload.deleted).to be_falsey
          end
        end

        context 'when subflow is not found' do
          it 'should handle non-existent subflow gracefully' do
            put :update, format: 'json', params: {
              id: 999999,
              workspace_id: Workspace.current.display_id,
              module_id: Workflow::WF_MODULES_LIST['ticket'],
              deleted: true
            }

            expect(response).to have_http_status(404)
          end
        end
      end

      context 'error response format' do
        before do
          configure_subflow_node(parent_workflow_1.events.first, subflow_to_delete)
        end

        it 'should return proper error format' do
          put :update, format: 'json', params: {
            id: subflow_to_delete.id,
            workspace_id: Workspace.current.display_id,
            module_id: Workflow::WF_MODULES_LIST['ticket'],
            token: subflow_to_delete.updated_at.to_i.to_s,
            deleted: true
          }

          expect(response).to have_http_status(409)
          expect(response.content_type).to include('application/json')

          json_response = JSON response.body, symbolize_names: true
          expect(json_response).to have_key(:code)
          expect(json_response[:code]).to eq('dependency_not_cleared')
        end
      end

      context 'integration with soft delete flow' do
        it 'should prevent subflow deletion and halt before actual soft delete occurs' do
          configure_subflow_node(parent_workflow_1.events.first, subflow_to_delete)

          put :update, format: 'json', params: {
            id: subflow_to_delete.id,
            workspace_id: Workspace.current.display_id,
            module_id: Workflow::WF_MODULES_LIST['ticket'],
            token: subflow_to_delete.updated_at.to_i.to_s,
            deleted: true
          }

          expect(response).to have_http_status(409)
          expect(subflow_to_delete.reload.deleted).to be_falsey
          expect(subflow_to_delete.status).to eq(Workflow::STATES[:active]) # Status unchanged
        end
      end
    end
  end

  context 'bulk_restore action validate_bulk_restore before_action' do
    let(:subflow_1) { create_test_subflow('Bulk Restore Subflow 1', Workflow::STATES[:inactive], 13001, 43001) }
    let(:subflow_2) { create_test_subflow('Bulk Restore Subflow 2', Workflow::STATES[:inactive], 13002, 43002) }
    let(:regular_workflow_1) { create_test_workflow('Bulk Restore Regular Workflow 1', Workflow::STATES[:inactive]) }
    let(:regular_workflow_2) { create_test_workflow('Bulk Restore Regular Workflow 2', Workflow::STATES[:inactive]) }

    before do
      it_ws.make_current
      Account.current.enable_er_wf_execution_job_id!  # Required dependency for er_subflows
      Account.current.enable_er_subflows!
      # Set workflows as deleted to simulate restore scenario
      [subflow_1, subflow_2, regular_workflow_1, regular_workflow_2].each do |workflow|
        workflow.update_columns(deleted: true)
      end
    end

    after do
      Account.current.enable_er_wf_execution_job_id!
      Account.current.enable_er_subflows!
      [subflow_1, subflow_2, regular_workflow_1, regular_workflow_2].each(&:destroy)
      Account.current.clear_er_subflows!
      Account.current.clear_er_wf_execution_job_id!
    end

    context 'when er_subflows feature is disabled' do
      before { Account.current.clear_er_subflows! }

      it 'should call validate_bulk_restore but allow regular workflows to proceed' do
        # validate_bulk_restore always runs, but SubflowRestoreValidation handles feature flag internally
        put :bulk_restore, format: 'json', params: {
          workspace_id: Workspace.current.display_id,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          workflows: [regular_workflow_1.id, regular_workflow_2.id]
        }

        expect(response).to have_http_status(204)
      end
    end

    context 'when er_subflows feature is enabled' do
      context 'when validation passes (validator returns valid? true)' do
        it 'should proceed with bulk_restore when no subflow conflicts exist' do
          # Ensure no name conflicts exist for subflows
          expect(subflow_1.name).not_to eq(subflow_2.name)

          # Mock SidekiqWorker to verify bulk_restore proceeds, allowing any SidekiqWorker calls
          allow(SidekiqWorker).to receive(:enqueue)
          expect(SidekiqWorker).to receive(:enqueue).with(
            WorkflowService::RestoreWorkflow,
            hash_including(
              wf_ids: [subflow_1.id, subflow_2.id],
              account_id: Account.current.id,
              workspace_id: Workspace.current.display_id.to_s, # workspace_id is passed as string
              current_user_id: User.current.id,
              acts_as_tenant: true
            )
          ).and_call_original

          put :bulk_restore, format: 'json', params: {
            workspace_id: Workspace.current.display_id,
            module_id: Workflow::WF_MODULES_LIST['ticket'],
            workflows: [subflow_1.id, subflow_2.id]
          }

          expect(response).to have_http_status(204)
        end

        it 'should proceed with bulk_restore for regular workflows without subflow validation' do
          # Mock SidekiqWorker to verify bulk_restore proceeds, allowing any SidekiqWorker calls
          allow(SidekiqWorker).to receive(:enqueue)
          expect(SidekiqWorker).to receive(:enqueue).with(
            WorkflowService::RestoreWorkflow,
            hash_including(
              wf_ids: [regular_workflow_1.id, regular_workflow_2.id],
              account_id: Account.current.id,
              workspace_id: Workspace.current.display_id.to_s, # workspace_id is passed as string
              current_user_id: User.current.id,
              acts_as_tenant: true
            )
          ).and_call_original

          put :bulk_restore, format: 'json', params: {
            workspace_id: Workspace.current.display_id,
            module_id: Workflow::WF_MODULES_LIST['ticket'],
            workflows: [regular_workflow_1.id, regular_workflow_2.id]
          }

          expect(response).to have_http_status(204)
        end

        it 'should proceed with bulk_restore for mixed workflow types when no conflicts exist' do
          # Mix of subflows and regular workflows
          workflow_ids = [subflow_1.id, regular_workflow_1.id, subflow_2.id, regular_workflow_2.id]

          # Mock SidekiqWorker to verify bulk_restore proceeds
          allow(SidekiqWorker).to receive(:enqueue)
          expect(SidekiqWorker).to receive(:enqueue).with(
            WorkflowService::RestoreWorkflow,
            {
              account_id: Account.current.id,
              acts_as_tenant: true,
              client_ip: nil,
              current_user_id: User.current.id,
              wf_ids: workflow_ids,
              workspace_id: Workspace.current.display_id.to_s
            }
          )

          put :bulk_restore, format: 'json', params: {
            workspace_id: Workspace.current.display_id,
            module_id: Workflow::WF_MODULES_LIST['ticket'],
            workflows: workflow_ids
          }

          expect(response).to have_http_status(204)
        end

        it 'should set correct job parameters when validation passes' do
          # Capture the enqueued job parameters
          job_params = nil
          allow(SidekiqWorker).to receive(:enqueue) do |_, params|
            job_params = params
          end

          put :bulk_restore, format: 'json', params: {
            workspace_id: Workspace.current.display_id,
            module_id: Workflow::WF_MODULES_LIST['ticket'],
            workflows: [subflow_1.id]
          }

          expect(response).to have_http_status(204)
          expect(job_params).to include(
            wf_ids: [subflow_1.id],
            account_id: Account.current.id,
            workspace_id: Workspace.current.display_id.to_s,
            current_user_id: User.current.id,
            client_ip: Thread.current[:client_ip],
            acts_as_tenant: true
          )
        end
      end

      context 'when validation fails (validator returns valid? false)' do
        let(:conflicting_subflow) { create_test_subflow(subflow_1.name, Workflow::STATES[:draft], 13003, 43003) }

        before do
          conflicting_subflow # Create the conflicting subflow
        end

        after do
          conflicting_subflow.destroy
        end

        it 'should not proceed with bulk_restore when subflow conflicts exist' do
          # Mock the SubflowRestoreValidation to fail
          allow_any_instance_of(WorkflowService::SubflowRestoreValidation).to receive(:valid?).and_return(false)

          # Create a real ActiveModel::Errors object for proper error handling
          temp_model = Class.new do
            include ActiveModel::Model
            include ActiveModel::Validations
          end
          temp_instance = temp_model.new
          temp_instance.errors.add(:subflow_restore, 'At least 1 other subflow already exists with the same name in the Draft state. Rename those subflows and try restoring again.')

          allow_any_instance_of(WorkflowService::SubflowRestoreValidation).to receive(:errors).and_return(temp_instance.errors)

          # Ensure SidekiqWorker is not called
          allow(SidekiqWorker).to receive(:enqueue)
          expect(SidekiqWorker).not_to receive(:enqueue).with(WorkflowService::RestoreWorkflow)

          put :bulk_restore, format: 'json', params: {
            workspace_id: Workspace.current.display_id,
            module_id: Workflow::WF_MODULES_LIST['ticket'],
            workflows: [subflow_1.id, subflow_2.id]
          }

          expect(response).to be_bad_request
          json_response = JSON response.body, symbolize_names: true
          expect(json_response[:errors]).to be_present
          expect(json_response[:errors].first[:field]).to eq('subflow_restore')
          expect(json_response[:errors].first[:message]).to eq('At least 1 other subflow already exists with the same name in the Draft state. Rename those subflows and try restoring again.')
        end

        it 'should render validation errors without proceeding to bulk_restore action' do
          # Mock the validation to fail with specific error
          allow_any_instance_of(WorkflowService::SubflowRestoreValidation).to receive(:valid?).and_return(false)

          temp_model = Class.new do
            include ActiveModel::Model
            include ActiveModel::Validations
          end
          temp_instance = temp_model.new
          temp_instance.errors.add(:subflow_restore, 'Multiple validation errors occurred')

          allow_any_instance_of(WorkflowService::SubflowRestoreValidation).to receive(:errors).and_return(temp_instance.errors)

          put :bulk_restore, format: 'json', params: {
            workspace_id: Workspace.current.display_id,
            module_id: Workflow::WF_MODULES_LIST['ticket'],
            workflows: [subflow_1.id]
          }

          expect(response).to be_bad_request
          json_response = JSON response.body, symbolize_names: true
          expect(json_response[:errors]).to be_present
          expect(json_response[:errors].first[:message]).to eq('Multiple validation errors occurred')
        end
      end

      context 'validation behavior verification' do
        it 'should call SubflowRestoreValidation with correct workflows' do
          workflow_ids = [subflow_1.id, subflow_2.id]
          expected_workflows = Account.current.all_subflows.where(id: workflow_ids)

          expect(WorkflowService::SubflowRestoreValidation).to receive(:new).with(expected_workflows).and_call_original

          put :bulk_restore, format: 'json', params: {
            workspace_id: Workspace.current.display_id,
            module_id: Workflow::WF_MODULES_LIST['ticket'],
            workflows: workflow_ids
          }
        end

        it 'should handle empty workflow list gracefully' do
          expect(WorkflowService::SubflowRestoreValidation).to receive(:new).with(Account.current.all_subflows.where(id: [])).and_call_original

          put :bulk_restore, format: 'json', params: {
            workspace_id: Workspace.current.display_id,
            module_id: Workflow::WF_MODULES_LIST['ticket'],
            workflows: []
          }

          expect(response).to have_http_status(204)
        end

        it 'should only validate subflows and filter out regular workflows' do
          # Mix of subflows and regular workflows
          workflow_ids = [subflow_1.id, regular_workflow_1.id, subflow_2.id, regular_workflow_2.id]

          # Expect only subflows to be passed to the validator
          expected_subflows = Account.current.all_subflows.where(id: workflow_ids)
          expect(WorkflowService::SubflowRestoreValidation).to receive(:new).with(expected_subflows).and_call_original

          put :bulk_restore, format: 'json', params: {
            workspace_id: Workspace.current.display_id,
            module_id: Workflow::WF_MODULES_LIST['ticket'],
            workflows: workflow_ids
          }

          expect(response).to have_http_status(204)
        end

        it 'should handle params[:ids] parameter format correctly' do
          workflow_ids = [subflow_1.id, subflow_2.id]
          expected_subflows = Account.current.all_subflows.where(id: workflow_ids)

          expect(WorkflowService::SubflowRestoreValidation).to receive(:new).with(expected_subflows).and_call_original

          put :bulk_restore, format: 'json', params: {
            workspace_id: Workspace.current.display_id,
            module_id: Workflow::WF_MODULES_LIST['ticket'],
            ids: workflow_ids
          }

          expect(response).to have_http_status(204)
        end
      end
    end
  end

  context 'workflow settings' do
    it 'should return workflow settings when present' do
      allow_any_instance_of(Account).to receive(:er_nonblocking_approvals?).and_return(true)
      allow_any_instance_of(Account).to receive(:er_workflow_settings?).and_return(true)
      get :settings, format: 'json', params: {}
      expect(response).to be_successful
      json_response = JSON response.body, symbolize_names: true
      expect(json_response[:workflow_settings][:non_blocking_approval]).to be_truthy
    end

    it 'should return access denied if non_blocking_approval is disabled' do
      allow_any_instance_of(Account).to receive(:er_nonblocking_approvals?).and_return(true)
      get :settings, format: 'json', params: {}
      expect(response).to have_http_status(403)
    end

    it 'should return default values for workflow settings when not present' do
      allow_any_instance_of(Account).to receive(:er_workflow_settings?).and_return(true)
      get :settings, format: 'json', params: {}
      expect(response).to be_successful
      json_response = JSON response.body, symbolize_names: true
      expect(json_response[:workflow_settings][:non_blocking_approval]).to be_falsey
    end

    it 'should update the settings' do
      allow_any_instance_of(Account).to receive(:er_workflow_settings?).and_return(true)
      put :update_settings, format: 'json', params: {
        workflow_settings: { non_blocking_approval: true }
      }
      expect(response).to have_http_status(204)
    end
  end

  private

  def seed_workflows(count: 40, status: Workflow::STATES[:active], module_id: Workflow::WF_MODULES_LIST['ticket'], populate_child_workflows: true)
    count.times do |i|
      create_workflow_base(
        name: "#{Faker::Name.name}_#{i}",
        module_id: module_id,
        status: status,
        workspace_id: Workspace.current.display_id,
        additional_config: {}
      )
    end
    create_child_workflows(parent_workflow_ids: account.workflows.where(module_id: module_id, status: status).first(10).collect(&:id)) if populate_child_workflows
  end

  def create_test_workflow(name = Faker::Name.name, status = Workflow::STATES[:active])
    workflow_hash = {
      name: name, description: '',
      status: status, position: nil, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1' }, 20_001 => { c: '2', r: '1' }, 40_001 => { c: '3', r: '1' } },
      workspace_id: Workspace.primary_workspace_display_id,
      events: [{
        wf_node: 1,
        data: { performer: { type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}" }, events: ["name": 'ticket_action', "value": 'create'] },
        flow: { 1 => 40_001 }, label: 'State impact',
        workspace_id: Workspace.primary_workspace_display_id,
        nodes: [
          action_hash(40_001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
        ]
      }]
    }
    create_consolidated_workflow(workflow_hash)
  end

  def create_test_subflow(name = Faker::Name.name, status = Workflow::STATES[:active], wf_node = nil, action_node = nil)
    # Generate unique wf_node if not provided
    wf_node ||= 11000 + rand(1000..9999)
    # Generate unique action node to avoid conflicts
    action_node ||= 40000 + rand(1000..9999)

    workflow_hash = {
      name: name, description: '',
      status: status, position: nil, module_id: Workflow::WF_MODULES_LIST['ticket'],
      workflow_type: 3,
      additional_config: { 1 => { c: '1', r: '1' }, 20_001 => { c: '2', r: '1' }, action_node => { c: '3', r: '1' } },
      workspace_id: Workspace.primary_workspace_display_id,
      subflow_defs: [{
        wf_node: wf_node,
        flow: { wf_node => action_node },
        nodes: [
          action_hash(action_node, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
        ]
      }]
    }
    create_consolidated_subflow(workflow_hash)
  end

  def create_child_workflows(parent_workflow_ids: [], status: Workflow::STATES[:draft])
    return if parent_workflow_ids.blank?
    parent_workflow_ids.each_with_index do |parent_id, index|
      create_workflow_base(
        name: "#{Faker::Name.name}_#{index}",
        module_id: Workflow::WF_MODULES_LIST['ticket'],
        status: status,
        workspace_id: Workspace.current.display_id,
        parent_id: parent_id,
        additional_config: {}
      )
    end
  end
end

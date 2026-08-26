# frozen_string_literal: true

# Direct calls on Admin::WorkflowsController so SimpleCov / diff coverage attributes lines to
# app/controllers/admin/workflows_controller.rb. Kept separate from workflows_subflows_payload_spec.rb
# so this file can be included in focused coverage runs and stays small for CI.
require 'spec_helper'
require_relative '../../support/routes_helper'

describe Admin::WorkflowsController, type: :controller do
  setup :activate_authlogic
  include RoutesHelper
  include TicketHelper
  include WorkflowsHelper
  include WorkspaceHelper
  include SendEmailTransformerHelper
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper
  include Itil::BoLegoHelper
  include ItamSpecHelper

  before(:each) do
    login_admin
  end

  before_all do
    @account.features.workflow.create
  end

  let(:ticket_module_id) { Workflow::WF_MODULES_LIST['ticket'] }
  let(:wc) { Admin::WorkflowsController.new }

  around do |example|
    previous_tenant = ActsAsTenant.current_tenant
    @account.make_current
    ActsAsTenant.current_tenant = @account
    Account.current.features.subflows.create unless Account.current.features_included?(:subflows)
    Account.current.enable_er_subflows!
    example.run
  ensure
    ActsAsTenant.current_tenant = previous_tenant
  end

  def ticket_trigger_event_hash
    {
      wf_node: 1,
      data: {
        performer: { type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}" },
        events: [{ name: 'ticket_action', value: 'create' }]
      },
      flow: { 1 => 20001, 20001 => 40001 },
      label: 'State changed',
      nodes: [
        filter_hash(20001, :any, 'ticket', 'ticket_workflow_type', 'is_not_included', nil, 'Service Request'),
        action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
      ]
    }
  end

  def ticket_automator_base_attrs(status)
    {
      name: Faker::Lorem.unique.sentence(word_count: 3),
      description: '',
      status: status,
      module_id: ticket_module_id,
      workflow_type: Workflow::TYPES[:event_based],
      workspace_id: Workspace.current.display_id,
      additional_config: { 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
      events: [ticket_trigger_event_hash]
    }
  end

  describe 'workflows_controller.rb subflows private methods (base class instance)' do
    # Line 548 is only executed when Workspace.current is not global (modifier + assignment).
    it 'empty_subflows_lists_hash assigns current_workspace when Workspace.current is primary (548)' do
      @account.make_current
      ActsAsTenant.current_tenant = @account
      primary_ws = @account.workspaces.find_by!(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      primary_ws.make_current
      wc.instance_variable_set(:@workflow, create_consolidated_workflow(ticket_automator_base_attrs(Workflow::STATES[:archive])))
      lists = wc.send(:empty_subflows_lists_hash)
      expect(lists).to eq({ global_workspace: [], current_workspace: [] })
      expect(Workspace.current.display_id).not_to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    end

    it 'empty_subflows_lists_hash skips current_workspace when Workspace.current is global (548 condition false)' do
      @account.make_current
      ActsAsTenant.current_tenant = @account
      @account.workspaces.find_by!(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
      wc.instance_variable_set(:@workflow, create_consolidated_workflow(ticket_automator_base_attrs(Workflow::STATES[:archive])))
      lists = wc.send(:empty_subflows_lists_hash)
      expect(lists).to eq({ global_workspace: [] })
      expect(lists).not_to have_key(:current_workspace)
    end

    it 'module_subflows_scope with exclude_ids (lines 514–520)' do
      parent = create_consolidated_workflow(ticket_automator_base_attrs(Workflow::STATES[:draft]))
      wc.instance_variable_set(:@workflow, parent)
      sf_keep = create_workflow(
        account_id: @account.id,
        module_id: ticket_module_id,
        workflow_type: Workflow::TYPES[:subflow],
        status: Workflow::STATES[:active],
        name: Faker::Lorem.unique.sentence(word_count: 2),
        workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      )
      sf_drop = create_workflow(
        account_id: @account.id,
        module_id: ticket_module_id,
        workflow_type: Workflow::TYPES[:subflow],
        status: Workflow::STATES[:active],
        name: Faker::Lorem.unique.sentence(word_count: 2),
        workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      )
      scope = wc.send(:module_subflows_scope, [sf_keep.id, sf_drop.id], [sf_drop.id])
      expect(scope.ids).to contain_exactly(sf_keep.id)
    end

    it 'subflows_payload_from_canvas_referenced_ids_only global workspace (lines 540–544, 547–549)' do
      ref = create_workflow(
        account_id: @account.id,
        module_id: ticket_module_id,
        workflow_type: Workflow::TYPES[:subflow],
        status: Workflow::STATES[:active],
        name: Faker::Lorem.unique.sentence(word_count: 2),
        workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      )
      archived_parent = create_consolidated_workflow(ticket_automator_base_attrs(Workflow::STATES[:archive]))
      wc.instance_variable_set(:@workflow, archived_parent)
      lists = wc.send(:subflows_payload_from_canvas_referenced_ids_only, [ref.id])
      row_ids = lists[:global_workspace].map { |r| r.is_a?(Hash) ? r['id'] : r.id }
      expect(row_ids).to include(ref.id)
    end

    it 'subflows_payload_from_canvas_referenced_ids_only primary workspace (547–549 current_workspace)' do
      @account.workspaces.find_by!(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
      ref = create_workflow(
        account_id: @account.id,
        module_id: ticket_module_id,
        workflow_type: Workflow::TYPES[:subflow],
        status: Workflow::STATES[:active],
        name: Faker::Lorem.unique.sentence(word_count: 2),
        workspace_id: Workspace.current.display_id
      )
      archived_parent = create_consolidated_workflow(ticket_automator_base_attrs(Workflow::STATES[:archive]))
      wc.instance_variable_set(:@workflow, archived_parent)
      lists = wc.send(:subflows_payload_from_canvas_referenced_ids_only, [ref.id])
      expect(lists.keys).to include(:current_workspace)
      cur_ids = lists[:current_workspace].map { |r| r.is_a?(Hash) ? r['id'] : r.id }
      expect(cur_ids).to include(ref.id)
    end

    it 'subflows_payload_for_parent_workflow_state draft branch (lines 530–534)' do
      sub = create_workflow(
        account_id: @account.id,
        module_id: ticket_module_id,
        workflow_type: Workflow::TYPES[:subflow],
        status: Workflow::STATES[:active],
        name: Faker::Lorem.unique.sentence(word_count: 2),
        workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      )
      draft_parent = create_consolidated_workflow(ticket_automator_base_attrs(Workflow::STATES[:draft]))
      configure_subflow_node(draft_parent.events.first, sub)
      draft_parent.reload
      composite = Workflow::ModuleFactory.get_composite_workflow(draft_parent)
      wc.instance_variable_set(:@workflow, draft_parent)
      wc.instance_variable_set(:@composite_workflow, composite)
      empty_scope = Account.current.workflows.none
      allow(wc).to receive(:fetch_global_subflows).and_return(empty_scope)
      allow(wc).to receive(:fetch_workspace_subflows).and_return(empty_scope)
      result = wc.send(:subflows_payload_for_parent_workflow_state)
      row_ids = result[:global_workspace].map { |r| r.is_a?(Hash) ? r['id'] : r.id }
      expect(row_ids).to include(sub.id)
    end

    it 'subflows_payload_for_parent_workflow_state non-draft else (lines 535–537)' do
      archived_parent = create_consolidated_workflow(ticket_automator_base_attrs(Workflow::STATES[:archive]))
      composite = Workflow::ModuleFactory.get_composite_workflow(archived_parent)
      wc.instance_variable_set(:@workflow, archived_parent)
      wc.instance_variable_set(:@composite_workflow, composite)
      result = wc.send(:subflows_payload_for_parent_workflow_state)
      expect(result[:global_workspace]).to eq([])
    end

    it 'add_subflow_hash_rows_for_ids with exclude_ids (565–573 + 519 via module_subflows_scope)' do
      parent = create_consolidated_workflow(ticket_automator_base_attrs(Workflow::STATES[:draft]))
      wc.instance_variable_set(:@workflow, parent)
      sf = create_workflow(
        account_id: @account.id,
        module_id: ticket_module_id,
        workflow_type: Workflow::TYPES[:subflow],
        status: Workflow::STATES[:active],
        name: Faker::Lorem.unique.sentence(word_count: 2),
        workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      )
      lists = { global_workspace: [] }
      wc.send(:add_subflow_hash_rows_for_ids, lists, [sf.id], [sf.id])
      expect(lists[:global_workspace]).to eq([])
    end

    it 'add_subflow_hash_rows_for_ids primary workspace fills current_workspace (575–581)' do
      @account.workspaces.find_by!(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
      parent = create_consolidated_workflow(ticket_automator_base_attrs(Workflow::STATES[:draft]))
      wc.instance_variable_set(:@workflow, parent)
      ws_sub = create_workflow(
        account_id: @account.id,
        module_id: ticket_module_id,
        workflow_type: Workflow::TYPES[:subflow],
        status: Workflow::STATES[:active],
        name: Faker::Lorem.unique.sentence(word_count: 2),
        workspace_id: Workspace.current.display_id
      )
      lists = { global_workspace: [], current_workspace: [] }
      wc.send(:add_subflow_hash_rows_for_ids, lists, [ws_sub.id], nil)
      cur_ids = lists[:current_workspace].map { |r| r.is_a?(Hash) ? r['id'] : r.id }
      expect(cur_ids).to include(ws_sub.id)
    end

    it 'add_subflow_hash_rows_for_ids global workspace returns after concat (line 575)' do
      @account.workspaces.find_by!(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
      parent = create_consolidated_workflow(ticket_automator_base_attrs(Workflow::STATES[:draft]))
      wc.instance_variable_set(:@workflow, parent)
      g = create_workflow(
        account_id: @account.id,
        module_id: ticket_module_id,
        workflow_type: Workflow::TYPES[:subflow],
        status: Workflow::STATES[:active],
        name: Faker::Lorem.unique.sentence(word_count: 2),
        workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      )
      lists = { global_workspace: [] }
      wc.send(:add_subflow_hash_rows_for_ids, lists, [g.id], nil)
      expect(lists[:global_workspace]).not_to be_empty
      expect(lists[:current_workspace]).to be_nil
    end
  end
end

# frozen_string_literal: true

require 'spec_helper'
require_relative '../../support/routes_helper'

# Canvas-referenced subflows payload for parent workflow state (+subflows_payload_for_parent_workflow_state+,
# +module_subflows_scope+, +add_subflow_hash_rows_for_ids+). Split from workflows_controller_spec.rb for CI speed.
# Lives at spec/controllers/admin/workflows_subflows_payload_spec.rb so CI globs (e.g. admin/*_spec.rb) pick it up.
# See also: workflows_controller_subflows_coverage_spec.rb, task_workflows_subflows_scope_spec.rb (CI coverage / slow-spec split).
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

  # Draft: +active_subflows_lists_from_fetch+ then +add_subflow_hash_rows_for_ids(lists, ref_ids, existing_ids)+
  # (+module_subflows_scope+ per workspace). Non-draft: +subflows_payload_from_canvas_referenced_ids_only+.
  # Mode-specific draft/archived/workspace/task paths run under +account_mode: :itsm+ and +account_mode: :msp+.
  describe 'subflows payload for parent workflow (canvas-referenced subflows)' do
    let(:ticket_module_id) { Workflow::WF_MODULES_LIST['ticket'] }
    let(:ticket_controller) { Admin::TicketWorkflowsController.new }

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

    shared_examples 'subflows payload draft archived workspace and task paths' do
      it 'for draft parent queries active subflow catalog via fetch_global_subflows' do
        draft_parent = create_consolidated_workflow(ticket_automator_base_attrs(Workflow::STATES[:draft]))
        controller = ticket_controller
        composite = Workflow::ModuleFactory.get_composite_workflow(draft_parent)
        controller.instance_variable_set(:@workflow, draft_parent)
        controller.instance_variable_set(:@composite_workflow, composite)

        empty_scope = Account.current.workflows.none
        allow(controller).to receive(:fetch_workspace_subflows).and_return(empty_scope)
        expect(controller).to receive(:fetch_global_subflows).and_return(empty_scope)

        controller.send(:subflows_payload_for_parent_workflow_state)
      end

      it 'for draft parent passes exclude_ids from catalog lists into add_subflow_hash_rows_for_ids' do
        subflow_in_global_catalog = create_workflow(
          account_id: @account.id,
          module_id: ticket_module_id,
          workflow_type: Workflow::TYPES[:subflow],
          status: Workflow::STATES[:active],
          name: Faker::Lorem.unique.sentence(word_count: 2),
          workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        )
        subflow_in_workspace_catalog = create_workflow(
          account_id: @account.id,
          module_id: ticket_module_id,
          workflow_type: Workflow::TYPES[:subflow],
          status: Workflow::STATES[:active],
          name: Faker::Lorem.unique.sentence(word_count: 2),
          workspace_id: Workspace.current.display_id
        )
        subflow_referenced_on_canvas_only = create_workflow(
          account_id: @account.id,
          module_id: ticket_module_id,
          workflow_type: Workflow::TYPES[:subflow],
          status: Workflow::STATES[:active],
          name: Faker::Lorem.unique.sentence(word_count: 2),
          workspace_id: Workspace.current.display_id
        )

        catalog_lists = {
          global_workspace: [subflow_in_global_catalog.attributes.slice('id', 'name', 'description')],
          current_workspace: [subflow_in_workspace_catalog.attributes.slice('id', 'name', 'description')]
        }
        canvas_ref_ids = [subflow_in_global_catalog.id, subflow_referenced_on_canvas_only.id]
        catalog_ids_for_exclude = [
          subflow_in_global_catalog.id,
          subflow_in_workspace_catalog.id
        ]

        draft_parent = create_consolidated_workflow(ticket_automator_base_attrs(Workflow::STATES[:draft]))
        controller = ticket_controller
        composite = Workflow::ModuleFactory.get_composite_workflow(draft_parent)
        controller.instance_variable_set(:@workflow, draft_parent)
        controller.instance_variable_set(:@composite_workflow, composite)

        allow(controller).to receive(:active_subflows_lists_from_fetch).and_return(catalog_lists)
        allow(controller).to receive(:collect_canvas_referenced_subflow_ids).with(composite).and_return(canvas_ref_ids)

        empty_scope = Account.current.workflows.none
        expect(controller).to receive(:module_subflows_scope).with(canvas_ref_ids, catalog_ids_for_exclude).and_return(empty_scope)
        expect(controller).to receive(:add_subflow_hash_rows_for_ids).with(
          catalog_lists,
          canvas_ref_ids,
          catalog_ids_for_exclude
        ).and_call_original

        result = controller.send(:subflows_payload_for_parent_workflow_state)
        expect(result).to eq(catalog_lists)
      end

      it 'for archived parent uses referenced-only path and does not query active subflow catalog' do
        archived_parent = create_consolidated_workflow(ticket_automator_base_attrs(Workflow::STATES[:archive]))
        controller = ticket_controller
        composite = Workflow::ModuleFactory.get_composite_workflow(archived_parent)
        controller.instance_variable_set(:@workflow, archived_parent)
        controller.instance_variable_set(:@composite_workflow, composite)

        expect(controller).not_to receive(:fetch_global_subflows)
        expect(controller).not_to receive(:fetch_workspace_subflows)

        result = controller.send(:subflows_payload_for_parent_workflow_state)
        expect(result[:global_workspace]).to eq([])
      end

      it 'merges canvas-referenced subflows as string-key hashes for the subflow modal' do
        referenced_subflow = create_workflow(
          account_id: @account.id,
          module_id: ticket_module_id,
          workflow_type: Workflow::TYPES[:subflow],
          status: Workflow::STATES[:active],
          name: Faker::Lorem.unique.sentence(word_count: 2),
          workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        )
        archived_parent = create_consolidated_workflow(ticket_automator_base_attrs(Workflow::STATES[:archive]))
        configure_subflow_node(archived_parent.events.first, referenced_subflow)
        archived_parent.reload

        controller = ticket_controller
        composite = Workflow::ModuleFactory.get_composite_workflow(archived_parent)
        controller.instance_variable_set(:@workflow, archived_parent)
        controller.instance_variable_set(:@composite_workflow, composite)

        result = controller.send(:subflows_payload_for_parent_workflow_state)
        row = result[:global_workspace].find do |r|
          rid = r.is_a?(Hash) ? r['id'] : r.id
          rid.to_i == referenced_subflow.id
        end
        expect(row).to be_present
        attrs = row.is_a?(Hash) ? row.stringify_keys : row.attributes.slice('id', 'name', 'description')
        expect(attrs.keys.map(&:to_s)).to match_array(%w[id name description])
        expect(attrs['id'].to_i).to eq(referenced_subflow.id)
        expect(attrs['name']).to eq(referenced_subflow.name)
        expect(attrs['description']).to eq(referenced_subflow.description)
      end

      context 'when current workspace is not global' do
        before do
          @account.make_current
          ActsAsTenant.current_tenant = @account
          @account.workspaces.find_by!(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
        end

        it 'merges archived referenced global subflow into global_workspace and initializes current_workspace' do
          referenced_subflow = create_workflow(
            account_id: @account.id,
            module_id: ticket_module_id,
            workflow_type: Workflow::TYPES[:subflow],
            status: Workflow::STATES[:active],
            name: Faker::Lorem.unique.sentence(word_count: 2),
            workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
          )
          archived_parent = create_consolidated_workflow(ticket_automator_base_attrs(Workflow::STATES[:archive]))
          configure_subflow_node(archived_parent.events.first, referenced_subflow)
          archived_parent.reload

          controller = ticket_controller
          composite = Workflow::ModuleFactory.get_composite_workflow(archived_parent)
          controller.instance_variable_set(:@workflow, archived_parent)
          controller.instance_variable_set(:@composite_workflow, composite)

          result = controller.send(:subflows_payload_for_parent_workflow_state)
          expect(result[:current_workspace]).to eq([])
          expect(result[:global_workspace].map { |h| h['id'] }).to include(referenced_subflow.id)
        end

        it 'merges archived referenced workspace subflow into current_workspace when ids match' do
          referenced_subflow = create_workflow(
            account_id: @account.id,
            module_id: ticket_module_id,
            workflow_type: Workflow::TYPES[:subflow],
            status: Workflow::STATES[:active],
            name: Faker::Lorem.unique.sentence(word_count: 2),
            workspace_id: Workspace.current.display_id
          )
          archived_parent = create_consolidated_workflow(ticket_automator_base_attrs(Workflow::STATES[:archive]))
          configure_subflow_node(archived_parent.events.first, referenced_subflow)
          archived_parent.reload

          controller = ticket_controller
          composite = Workflow::ModuleFactory.get_composite_workflow(archived_parent)
          controller.instance_variable_set(:@workflow, archived_parent)
          controller.instance_variable_set(:@composite_workflow, composite)

          result = controller.send(:subflows_payload_for_parent_workflow_state)
          expect(result[:current_workspace].map { |h| h['id'] }).to include(referenced_subflow.id)
        end

        it 'for draft parent loads current workspace rows via fetch_workspace_subflows' do
          draft_parent = create_consolidated_workflow(ticket_automator_base_attrs(Workflow::STATES[:draft]))
          controller = ticket_controller
          composite = Workflow::ModuleFactory.get_composite_workflow(draft_parent)
          controller.instance_variable_set(:@workflow, draft_parent)
          controller.instance_variable_set(:@composite_workflow, composite)

          empty_scope = Account.current.workflows.none
          allow(controller).to receive(:fetch_global_subflows).and_return(empty_scope)
          expect(controller).to receive(:fetch_workspace_subflows).and_return(empty_scope)

          controller.send(:subflows_payload_for_parent_workflow_state)
        end
      end

      context 'task automators' do
        let(:task_module_id) { Workflow::WF_MODULES_LIST['ittask'] }
        let(:task_workflows_controller) { Admin::TaskWorkflowsController.new }

        def task_automator_base_attrs(status)
          base = ticket_automator_base_attrs(status)
          base.merge(
            module_id: task_module_id,
            additional_config: base[:additional_config].merge(
              task_parent_id: Va::TaskWfAutomationDefinition::TASK_PARENT_INVERTED[:ticket]
            )
          )
        end

        it 'applies task subflow filter via module_subflows_scope when merging archived referenced subflows' do
          referenced_subflow = create_workflow(
            account_id: @account.id,
            module_id: task_module_id,
            workflow_type: Workflow::TYPES[:subflow],
            status: Workflow::STATES[:active],
            name: Faker::Lorem.unique.sentence(word_count: 2),
            workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
            additional_config: {
              task_parent_id: Va::TaskWfAutomationDefinition::TASK_PARENT_INVERTED[:ticket]
            }
          )
          archived_parent = create_consolidated_workflow(task_automator_base_attrs(Workflow::STATES[:archive]))
          configure_subflow_node(archived_parent.events.first, referenced_subflow)
          archived_parent.reload

          controller = task_workflows_controller
          composite = Workflow::ModuleFactory.get_composite_workflow(archived_parent)
          controller.instance_variable_set(:@workflow, archived_parent)
          controller.instance_variable_set(:@composite_workflow, composite)

          expect(controller).to receive(:module_subflows_scope).and_call_original
          result = controller.send(:subflows_payload_for_parent_workflow_state)
          expect(result[:global_workspace].map { |h| h['id'] }).to include(referenced_subflow.id)
        end
      end
    end

    it 'calls collect_canvas_referenced_subflow_ids once when building subflows payload' do
      referenced_subflow = create_workflow(
        account_id: @account.id,
        module_id: ticket_module_id,
        workflow_type: Workflow::TYPES[:subflow],
        status: Workflow::STATES[:active],
        name: Faker::Lorem.unique.sentence(word_count: 2),
        workspace_id: Workspace.current.display_id
      )
      parent = create_consolidated_workflow(ticket_automator_base_attrs(Workflow::STATES[:draft]))
      configure_subflow_node(parent.events.first, referenced_subflow)
      parent.reload

      controller = ticket_controller
      composite = Workflow::ModuleFactory.get_composite_workflow(parent)
      controller.instance_variable_set(:@workflow, parent)
      controller.instance_variable_set(:@composite_workflow, composite)

      empty_scope = Account.current.workflows.none
      allow(controller).to receive(:fetch_global_subflows).and_return(empty_scope)
      allow(controller).to receive(:fetch_workspace_subflows).and_return(empty_scope)

      expect(controller).to receive(:collect_canvas_referenced_subflow_ids).with(composite).once.and_call_original

      controller.send(:subflows_payload_for_parent_workflow_state)
    end

    it 'for inactive parent uses referenced-only path and does not query active subflow catalog' do
      inactive_parent = create_consolidated_workflow(ticket_automator_base_attrs(Workflow::STATES[:inactive]))
      controller = ticket_controller
      composite = Workflow::ModuleFactory.get_composite_workflow(inactive_parent)
      controller.instance_variable_set(:@workflow, inactive_parent)
      controller.instance_variable_set(:@composite_workflow, composite)

      expect(controller).not_to receive(:fetch_global_subflows)
      expect(controller).not_to receive(:fetch_workspace_subflows)

      result = controller.send(:subflows_payload_for_parent_workflow_state)
      expect(result[:global_workspace]).to eq([])
    end

    it 'for active parent uses referenced-only path and does not query active subflow catalog' do
      active_parent = create_consolidated_workflow(ticket_automator_base_attrs(Workflow::STATES[:active]))
      controller = ticket_controller
      composite = Workflow::ModuleFactory.get_composite_workflow(active_parent)
      controller.instance_variable_set(:@workflow, active_parent)
      controller.instance_variable_set(:@composite_workflow, composite)

      expect(controller).not_to receive(:fetch_global_subflows)
      expect(controller).not_to receive(:fetch_workspace_subflows)

      result = controller.send(:subflows_payload_for_parent_workflow_state)
      expect(result[:global_workspace]).to eq([])
    end

    describe 'private subflow payload helpers' do
      it 'module_subflows_scope applies exclude_ids when present' do
        parent = create_consolidated_workflow(ticket_automator_base_attrs(Workflow::STATES[:draft]))
        controller = ticket_controller
        controller.instance_variable_set(:@workflow, parent)
        sf_included = create_workflow(
          account_id: @account.id,
          module_id: ticket_module_id,
          workflow_type: Workflow::TYPES[:subflow],
          status: Workflow::STATES[:active],
          name: Faker::Lorem.unique.sentence(word_count: 2),
          workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        )
        sf_excluded = create_workflow(
          account_id: @account.id,
          module_id: ticket_module_id,
          workflow_type: Workflow::TYPES[:subflow],
          status: Workflow::STATES[:active],
          name: Faker::Lorem.unique.sentence(word_count: 2),
          workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        )
        scope = controller.send(:module_subflows_scope, [sf_included.id, sf_excluded.id], [sf_excluded.id])
        expect(scope.ids).to contain_exactly(sf_included.id)
      end

      it 'empty_subflows_lists_hash adds current_workspace when workspace is not global' do
        @account.make_current
        ActsAsTenant.current_tenant = @account
        @account.workspaces.find_by!(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
        controller = ticket_controller
        controller.instance_variable_set(:@workflow, create_consolidated_workflow(ticket_automator_base_attrs(Workflow::STATES[:archive])))
        lists = controller.send(:empty_subflows_lists_hash)
        expect(lists).to eq({ global_workspace: [], current_workspace: [] })
      end

      it 'add_subflow_hash_rows_for_ids fills current_workspace when workspace is not global' do
        @account.make_current
        ActsAsTenant.current_tenant = @account
        @account.workspaces.find_by!(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
        parent = create_consolidated_workflow(ticket_automator_base_attrs(Workflow::STATES[:draft]))
        controller = ticket_controller
        controller.instance_variable_set(:@workflow, parent)
        ws_subflow = create_workflow(
          account_id: @account.id,
          module_id: ticket_module_id,
          workflow_type: Workflow::TYPES[:subflow],
          status: Workflow::STATES[:active],
          name: Faker::Lorem.unique.sentence(word_count: 2),
          workspace_id: Workspace.current.display_id
        )
        lists = { global_workspace: [], current_workspace: [] }
        controller.send(:add_subflow_hash_rows_for_ids, lists, [ws_subflow.id], nil)
        row_ids = lists[:current_workspace].map { |r| r.is_a?(Hash) ? r['id'] : r.id }
        expect(row_ids).to include(ws_subflow.id)
      end

      it 'add_subflow_hash_rows_for_ids returns after global concat when workspace is global' do
        @account.make_current
        ActsAsTenant.current_tenant = @account
        @account.workspaces.find_by!(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
        parent = create_consolidated_workflow(ticket_automator_base_attrs(Workflow::STATES[:draft]))
        controller = ticket_controller
        controller.instance_variable_set(:@workflow, parent)
        global_subflow = create_workflow(
          account_id: @account.id,
          module_id: ticket_module_id,
          workflow_type: Workflow::TYPES[:subflow],
          status: Workflow::STATES[:active],
          name: Faker::Lorem.unique.sentence(word_count: 2),
          workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        )
        lists = { global_workspace: [] }
        controller.send(:add_subflow_hash_rows_for_ids, lists, [global_subflow.id], nil)
        expect(lists[:global_workspace]).not_to be_empty
        expect(lists[:current_workspace]).to be_nil
      end
    end

    # Exercises WorkflowsController private methods without stubbing +module_subflows_scope+ (CI diff coverage).
    describe 'full subflows payload stack' do
      it 'draft parent runs subflows_payload_for_parent_workflow_state with real module_subflows_scope' do
        subflow_on_canvas = create_workflow(
          account_id: @account.id,
          module_id: ticket_module_id,
          workflow_type: Workflow::TYPES[:subflow],
          status: Workflow::STATES[:active],
          name: Faker::Lorem.unique.sentence(word_count: 2),
          workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        )
        draft_parent = create_consolidated_workflow(ticket_automator_base_attrs(Workflow::STATES[:draft]))
        configure_subflow_node(draft_parent.events.first, subflow_on_canvas)
        draft_parent.reload

        controller = ticket_controller
        composite = Workflow::ModuleFactory.get_composite_workflow(draft_parent)
        controller.instance_variable_set(:@workflow, draft_parent)
        controller.instance_variable_set(:@composite_workflow, composite)

        empty_scope = Account.current.workflows.none
        allow(controller).to receive(:fetch_global_subflows).and_return(empty_scope)
        allow(controller).to receive(:fetch_workspace_subflows).and_return(empty_scope)

        result = controller.send(:subflows_payload_for_parent_workflow_state)
        row_ids = result[:global_workspace].map { |r| r.is_a?(Hash) ? r['id'] : r.id }
        expect(row_ids).to include(subflow_on_canvas.id)
      end

      it 'draft parent on primary workspace runs active_subflows_lists_from_fetch with current_workspace' do
        @account.make_current
        ActsAsTenant.current_tenant = @account
        @account.workspaces.find_by!(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current

        subflow_on_canvas = create_workflow(
          account_id: @account.id,
          module_id: ticket_module_id,
          workflow_type: Workflow::TYPES[:subflow],
          status: Workflow::STATES[:active],
          name: Faker::Lorem.unique.sentence(word_count: 2),
          workspace_id: Workspace.current.display_id
        )
        draft_parent = create_consolidated_workflow(ticket_automator_base_attrs(Workflow::STATES[:draft]))
        configure_subflow_node(draft_parent.events.first, subflow_on_canvas)
        draft_parent.reload

        controller = ticket_controller
        composite = Workflow::ModuleFactory.get_composite_workflow(draft_parent)
        controller.instance_variable_set(:@workflow, draft_parent)
        controller.instance_variable_set(:@composite_workflow, composite)

        empty_scope = Account.current.workflows.none
        allow(controller).to receive(:fetch_global_subflows).and_return(empty_scope)
        allow(controller).to receive(:fetch_workspace_subflows).and_return(empty_scope)

        result = controller.send(:subflows_payload_for_parent_workflow_state)
        expect(result).to have_key(:current_workspace)
        cur_ids = result[:current_workspace].map { |r| r.is_a?(Hash) ? r['id'] : r.id }
        expect(cur_ids).to include(subflow_on_canvas.id)
      end

      it 'subflows_payload_from_canvas_referenced_ids_only builds lists via empty_subflows_lists_hash and merge' do
        referenced_subflow = create_workflow(
          account_id: @account.id,
          module_id: ticket_module_id,
          workflow_type: Workflow::TYPES[:subflow],
          status: Workflow::STATES[:active],
          name: Faker::Lorem.unique.sentence(word_count: 2),
          workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        )
        archived_parent = create_consolidated_workflow(ticket_automator_base_attrs(Workflow::STATES[:archive]))
        controller = ticket_controller
        controller.instance_variable_set(:@workflow, archived_parent)

        lists = controller.send(:subflows_payload_from_canvas_referenced_ids_only, [referenced_subflow.id])
        row_ids = lists[:global_workspace].map { |r| r.is_a?(Hash) ? r['id'] : r.id }
        expect(row_ids).to include(referenced_subflow.id)
      end
    end

    # TaskWorkflowsController#module_subflows_scope and WorkflowsController direct coverage: see
    # task_workflows_subflows_scope_spec.rb and workflows_controller_subflows_coverage_spec.rb

    context 'when account is ITSM', account_mode: :itsm do
      include_examples 'subflows payload draft archived workspace and task paths'
    end

    context 'when account is MSP', account_mode: :msp do
      include_examples 'subflows payload draft archived workspace and task paths'
    end
  end
end

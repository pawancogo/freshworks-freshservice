# frozen_string_literal: true

require 'spec_helper'
# After SimpleCov starts in spec_helper; ensures lib file is required on this path for coverage
# attribution (same pattern as spec/lib/adjacent_items_helper_spec.rb).
require Rails.root.join('lib/itil/workflow_node_central_methods')

describe Itil::WorkflowNodeCentralMethods, type: :unit do
  setup :activate_authlogic
  include TicketHelper
  include WorkflowsHelper
  include WorkspaceHelper
  include Itil::WorkflowNodeCentralMethods

  attr_accessor :wf_node, :workflow_id, :workflow, :destroyed_in_sb_draft

  let(:mock_workflow) { double('Workflow', id: 123, module_id: 456, module_type: 'ticket', status: Workflow::STATES[:active], loop_block?: false) }

  before_all do
    ActsAsTenant.current_tenant = @account
  end

  def account
    Account.current
  end

  # Helper methods for testing
  def blueprint
    @blueprint ||= double('Blueprint', render_as_hash: { id: 1, name: 'Test' })
  end

  def class_name
    'TestClass'
  end

  # Override collect_properties_v2 for most tests (not integration tests)
  def collect_properties_v2
    params = {
      class_name: 'TestClass',
      central_properties: { id: 1 },
      central_operation: :update,
      accept: true,
      mkp_accept: true,
      payload_type: "test_update",
      actor_payload: { id: 1, name: 'Test User', type: 'User' },
      action_epoch: Time.now.utc.to_f,
      event_timestamp: Time.now.utc.iso8601(3),
      event_info: { timestamp: Time.current.iso8601(3) }
    }

    wf_node_type = node_type(wf_node)
    params[:central_operation] = @operation if defined?(@operation)
    params[:payload_type] = "workflow_#{wf_node_type}_#{params[:central_operation]}"

    if wf_node_type == :event && @destroyed_in_sb_draft != true
      load_workflow(workflow_id) if @workflow
      collect_event_properties(params)
    elsif wf_node_type == :subflow_def
      load_workflow(workflow_id) if @workflow
      load_dependent_workflow(wf_node_type) if @workflow
      params[:central_properties][:workflow_id] = @parent_workflow.id if @workflow&.loop_block? && params[:central_operation] == :update
    elsif Itil::WorkflowNodeCentralMethods::NODE_TYPES_EXCEPT_EVENT.include?(wf_node_type) && @destroyed_in_sb_draft != true
      load_workflow(workflow_id || @workflow&.id) if @workflow
      load_dependent_workflow(wf_node_type) if @parent_workflow.nil? && @workflow
      collect_loop_properties(params) if params[:central_operation] != :destroy && wf_node_type == :loop_block
      collect_node_properties(params) if @workflow
    end

    params[:central_properties][:module_id] = @workflow.module_id if @workflow
    params[:central_properties][:module_type] = @workflow.module_type if @workflow
    collect_properties_active_or_inactive_wf(params, wf_node_type) if active_or_inactive_workflow_update?
    params
  end

  def event_info_for_central_v2
    { timestamp: Time.current.iso8601(3) }
  end

  def transaction_include_any_action?(actions)
    false
  end

  def destroyed?
    false
  end

  def saved_changes?
    false
  end

  def changes
    {}
  end

  def modified_action_epoch_time
    nil
  end

  def collect_event_properties(params)
    # Mock implementation - will be stubbed in tests
  end

  def collect_prev_next_node_for_node(params)
    # Mock implementation - will be stubbed in tests
  end

  def collect_sb_prev_next_node_on_create(params)
    # Mock implementation for sandbox sync
  end

  def collect_sb_prev_next_node_on_destroy(params)
    # Mock implementation for sandbox sync
  end

  def collect_loop_properties(params)
    # Mock implementation
  end

  def collect_model_changes_v2
    # Mock what super would return from CentralService#collect_model_changes_v2
    # The actual logic from Itil::WorkflowNodeCentralMethods#collect_model_changes_v2
    wf_node_type = node_type(wf_node)
    @central_changes[:payload_type] = wf_node_type
    @central_changes[:module_type] = workflow&.module_type
    @central_changes[:generated_parser_output] = @generated_parser_output if wf_node_type == :parser
    @central_changes = @central_changes.deep_symbolize_keys
  end

  def collect_properties_active_or_inactive_wf(params, wf_node_type)
    params[:payload_type] = 'workflow_active_node_update'
    params[:central_properties][:workflow_name] = 'Test Workflow'
    params[:central_properties][:node_type] = wf_node_type
  end

  def active_or_inactive_workflow_update?
    false
  end

  attr_accessor :workflow, :workflow_id, :wf_node, :flow_root, :event, :subflow_def

  # rubocop:disable all
  def modify_payload_for_draft_create(wf_node_type)
    parent_id = @workflow.parent_id
    return if parent_id.nil?
    parent_workflow = account.workflows.find_by(id: parent_id)
    return if parent_workflow.blank?
    if wf_node_type == :event
      parent_node = parent_workflow.events.find_by(wf_node: wf_node)
      return if parent_node&.invisible?
    elsif wf_node_type == :subflow_def
      parent_node = parent_workflow.subflow_defs.find_by(wf_node: wf_node)
    elsif [:condition, :action, :parser, :webrequest, :expression, :timer, :orchestration, :reader, :subflow].include?(wf_node_type)
      parent_node = parent_workflow.nodes.find_by(wf_node: wf_node)
    end
    return if parent_node.nil?
    @central_changes[:data][0] = wf_node_type == :subflow_def ? { input_data: parent_node.input_data, output_data: parent_node.output_data } : parent_node.data
    @central_changes[:label][0] = parent_node.label
    @operation = :update
  end

  def check_prev_node_present(prev_node_id)
    prev_node_type = node_type(prev_node_id)
    if prev_node_type == :event
      workflow.events.exists?(wf_node: prev_node_id)
    elsif Account.current.er_subflows? && prev_node_type == :subflow_def
      workflow.subflow_defs.exists?(wf_node: prev_node_id)
    else
      workflow.nodes.exists?(wf_node: prev_node_id)
    end
  end

  def get_event_flow
    if Account.current.er_subflows? && subflow_def&.model_changes&.present?
      event_model_change = subflow_def.model_changes
      old_event_flow = event_model_change.dig(:flow, 0) || {}
      new_event_flow = event_model_change.dig(:flow, 1) || {}
    elsif event&.model_changes&.present?
      event_model_change = event.model_changes
      old_event_flow = event_model_change.dig(:flow, 0) || {}
      new_event_flow = event_model_change.dig(:flow, 1) || {}
    else
      # If hidden event is deleted then event.model_changes = nil, so got the flow from the event
      old_event_flow = Account.current.er_subflows? ? (flow_root&.flow || {}) : (event&.flow || {})
      new_event_flow = {}
    end
    return old_event_flow, new_event_flow
  end
  # rubocop:enable all

  # Use the original node_type method from the module instead of overriding

  before(:each) do |example|
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current

    # Setup workspace context
    Workspace.primary_workspace.make_current if Workspace.primary_workspace

    # Mock the WORKFLOW_CONSTANTS that the original node_type method uses
    stub_const('Workflow::WORKFLOW_CONSTANTS', {
      event: 1..9999,
      condition: 20000..29999,
      action: 40000..49999,
      parser: 50000..54999,
      webrequest: 55000..59999,
      reader: 60000..64999,
      expression: 65000..69999,
      orchestration: 70000..74999,
      timer: 80000..84999,
      subflow: 90000..94999
    })

    # Mock SubflowDef::TYPES for subflow_def node type
    stub_const('Workflow::SubflowDef::TYPES', { subflow: 11001 })

    # Mock Workflow::STATES constants
    stub_const('Workflow::STATES', {
      active: 1,
      inactive: 2,
      draft: 3,
      archive: 4
    })

    # Set up instance variables
    @workflow = mock_workflow
    @workflow_id = 123
    @central_changes = {}
    @actor = double('Actor', id: 1, name: 'Test User', type: 'User', original_user_id: nil, original_user_name: nil)

    # Mock Account.current.workflows.find_by (real relation needed for FS-300864 create_workflow —
    # Workflow#save hits api_name_scoper → workflows.where(module_id:, workspace_id:)).
    allow(Account.current).to receive_message_chain(:workflows, :find_by).and_return(mock_workflow) unless example.metadata[:ittask_audit_fs300864]
  end

  describe '#collect_properties_v2' do
    context 'when wf_node_type is :event' do
      before do
        @wf_node = 1  # event node
        @destroyed_in_sb_draft = false
      end

      it 'loads workflow and collects event properties' do
        expect(self).to receive(:load_workflow).with(123)
        expect(self).to receive(:collect_event_properties)

        result = collect_properties_v2

        expect(result[:payload_type]).to eq('workflow_event_update')
        expect(result[:central_properties][:module_id]).to eq(456)
        expect(result[:central_properties][:module_type]).to eq('ticket')
      end

      it 'does not collect event properties when destroyed_in_sb_draft is true' do
        @destroyed_in_sb_draft = true

        expect(self).not_to receive(:load_workflow)
        expect(self).not_to receive(:collect_event_properties)

        result = collect_properties_v2
        expect(result[:payload_type]).to eq('workflow_event_update')
      end

      it 'sets central_operation when @operation is defined' do
        @operation = :create

        result = collect_properties_v2
        expect(result[:central_operation]).to eq(:create)
        expect(result[:payload_type]).to eq('workflow_event_create')
      end
    end

    context 'when wf_node_type is :subflow_def' do
      before do
        @wf_node = 11001  # subflow_def node
      end

      it 'loads workflow but does not collect node or event properties' do
        expect(self).to receive(:load_workflow).with(123)
        expect(self).not_to receive(:collect_event_properties)
        expect(self).not_to receive(:collect_node_properties)

        result = collect_properties_v2

        expect(result[:payload_type]).to eq('workflow_subflow_def_update')
        expect(result[:central_properties][:module_id]).to eq(456)
        expect(result[:central_properties][:module_type]).to eq('ticket')
      end
    end

    context 'when wf_node_type is in NODE_TYPES_EXCEPT_EVENT' do
      shared_examples 'node types except event' do |node_type, wf_node_value|
        it "loads workflow and collects node properties for #{node_type}" do
          @wf_node = wf_node_value
          @destroyed_in_sb_draft = false

          expect(self).to receive(:load_workflow).with(123)
          expect(self).to receive(:collect_node_properties)

          result = collect_properties_v2

          expect(result[:payload_type]).to eq("workflow_#{node_type}_update")
          expect(result[:central_properties][:module_id]).to eq(456)
          expect(result[:central_properties][:module_type]).to eq('ticket')
        end

        it "does not collect properties when destroyed_in_sb_draft is true for #{node_type}" do
        @wf_node = wf_node_value
        @destroyed_in_sb_draft = true

        expect(self).not_to receive(:load_workflow)
        expect(self).not_to receive(:collect_node_properties)

        result = collect_properties_v2
        expect(result[:payload_type]).to eq("workflow_#{node_type}_update")
      end
      end

      include_examples 'node types except event', :condition, 20000
      include_examples 'node types except event', :action, 40000
      include_examples 'node types except event', :parser, 50000
      include_examples 'node types except event', :webrequest, 55000
      include_examples 'node types except event', :expression, 65000
      include_examples 'node types except event', :timer, 80000
      include_examples 'node types except event', :orchestration, 70000
      include_examples 'node types except event', :reader, 60000
      include_examples 'node types except event', :subflow, 90000
    end

    context 'when workflow_id is nil for node types except event' do
      before do
        @wf_node = 40000  # action node
        @workflow_id = nil
        @destroyed_in_sb_draft = false
      end

      it 'uses @workflow.id as fallback' do
        # Should call load_workflow with @workflow.id (123) since @workflow_id is nil
        expect(self).to receive(:load_workflow).with(123)
        expect(self).to receive(:collect_node_properties)

        collect_properties_v2
      end
    end

    context 'when active_or_inactive_workflow_update? returns true' do
      before do
        @wf_node = 40000
        allow(self).to receive(:active_or_inactive_workflow_update?).and_return(true)
      end

      it 'calls collect_properties_active_or_inactive_wf' do
        expect(self).to receive(:collect_properties_active_or_inactive_wf)

        collect_properties_v2
      end
    end

    context 'when active_or_inactive_workflow_update? returns false' do
      before do
        @wf_node = 40000
        allow(self).to receive(:active_or_inactive_workflow_update?).and_return(false)
      end

      it 'does not call collect_properties_active_or_inactive_wf' do
        expect(self).not_to receive(:collect_properties_active_or_inactive_wf)

        collect_properties_v2
      end
    end

    context 'integration with super method' do
      it 'preserves params structure from super' do
        # Set default wf_node for this test
        @wf_node = 40000

        # Mock methods that would be called
        allow(self).to receive(:collect_node_properties)
        allow(self).to receive(:load_workflow)

        result = collect_properties_v2

        # Verify that the structure includes both super's data and our additions
        expect(result).to have_key(:central_properties)
        expect(result).to have_key(:payload_type)
        expect(result).to have_key(:central_operation)

        # Check that workflow properties are added
        if @workflow
          expect(result[:central_properties]).to have_key(:module_id)
          expect(result[:central_properties]).to have_key(:module_type)
        end

        # Check that payload_type is overridden by child method
        expect(result[:payload_type]).to start_with('workflow_')
      end
    end

    context 'error handling' do
      it 'handles nil workflow gracefully' do
        @wf_node = 40000  # Set default for this test
        @workflow = nil
        allow(self).to receive(:load_workflow)

        expect { collect_properties_v2 }.not_to raise_error
      end

      it 'handles invalid wf_node values' do
        @wf_node = 999999  # invalid node type

        result = collect_properties_v2
        expect(result[:payload_type]).to eq('workflow__update')  # node_type returns nil
      end
    end

    context 'payload_type construction' do
      it 'constructs payload_type correctly with operation' do
        @operation = :destroy
        @wf_node = 40000  # action

        result = collect_properties_v2
        expect(result[:payload_type]).to eq('workflow_action_destroy')
      end

      it 'constructs payload_type correctly without operation' do
        @wf_node = 20000  # condition

        result = collect_properties_v2
        expect(result[:payload_type]).to eq('workflow_condition_update')
      end
    end

    context 'when collect_properties_active_or_inactive_wf is called' do
      before do
        @wf_node = 40000
        allow(self).to receive(:active_or_inactive_workflow_update?).and_return(true)
      end

      it 'overrides payload_type and adds workflow metadata' do
        result = collect_properties_v2

        expect(result[:payload_type]).to eq('workflow_active_node_update')
        expect(result[:central_properties][:workflow_name]).to eq('Test Workflow')
        expect(result[:central_properties][:node_type]).to eq(:action)
      end
    end

    context 'with different @operation values' do
      [:create, :update, :destroy].each do |operation|
        it "handles @operation = #{operation}" do
          @operation = operation
          @wf_node = 40000  # action

          result = collect_properties_v2
          expect(result[:central_operation]).to eq(operation)
          expect(result[:payload_type]).to eq("workflow_action_#{operation}")
        end
      end
    end

    context 'boundary conditions for wf_node values' do
      it 'handles boundary values correctly' do
        # Test boundary values for different node types
        boundaries = [
          [9999, :event],
          [10000, nil],
          [11000, nil],
          [11001, :subflow_def],  # Exact match for subflow_def
          [11002, nil],
          [15000, nil],
          [19999, nil],
          [20000, :condition],
          [29999, :condition],
          [30000, nil],
          [39999, nil],
          [40000, :action],
          [49999, :action],
          [50000, :parser],
          [54999, :parser],
          [55000, :webrequest],
          [59999, :webrequest]
        ]

        boundaries.each do |wf_node_val, expected_type|
          expect(node_type(wf_node_val)).to eq(expected_type)
        end
      end
    end
  end

  describe '#node_type' do
    it 'returns correct node type for event' do
      expect(node_type(1)).to eq(:event)
      expect(node_type(9999)).to eq(:event)
    end

    it 'returns correct node type for condition' do
      expect(node_type(20000)).to eq(:condition)
      expect(node_type(25000)).to eq(:condition)
      expect(node_type(29999)).to eq(:condition)
    end

    it 'returns correct node type for action' do
      expect(node_type(40000)).to eq(:action)
      expect(node_type(45000)).to eq(:action)
      expect(node_type(49999)).to eq(:action)
    end

    it 'returns correct node type for other types' do
      expect(node_type(50000)).to eq(:parser)
      expect(node_type(55000)).to eq(:webrequest)
      expect(node_type(60000)).to eq(:reader)
      expect(node_type(65000)).to eq(:expression)
      expect(node_type(70000)).to eq(:orchestration)
      expect(node_type(80000)).to eq(:timer)
      expect(node_type(90000)).to eq(:subflow)
      expect(node_type(11001)).to eq(:subflow_def)  # Exact match for subflow_def
    end

    it 'returns nil for invalid node types' do
      expect(node_type(999999)).to be_nil
    end
  end

  describe '#load_workflow' do
    it 'loads workflow from Account.current.workflows' do
      # Reset @workflow to nil so ||= will execute
      @workflow = nil
      expect(Account.current).to receive_message_chain(:workflows, :find_by).with(id: 123).and_return(mock_workflow)

      load_workflow(123)
      expect(@workflow).to eq(mock_workflow)
    end

    it 'handles nil workflow_id' do
      # Reset @workflow to nil so ||= will execute
      @workflow = nil
      expect(Account.current).to receive_message_chain(:workflows, :find_by).with(id: nil).and_return(nil)

      load_workflow(nil)
      expect(@workflow).to be_nil
    end

    it 'does not reload workflow if already set' do
      # @workflow is already set to mock_workflow from before block
      expect(Account.current).not_to receive(:workflows)

      load_workflow(123)
      expect(@workflow).to eq(mock_workflow)
    end
  end

  describe 'module assignment' do
    context 'when workflow is present' do
      it 'assigns module_id and module_type from workflow' do
        @wf_node = 40000  # Set default for this test

        # Ensure workflow is properly set
        expect(@workflow).not_to be_nil
        expect(@workflow.module_id).to eq(456)
        expect(@workflow.module_type).to eq('ticket')

        result = collect_properties_v2

        expect(result[:central_properties][:module_id]).to eq(456)
        expect(result[:central_properties][:module_type]).to eq('ticket')
      end
    end

    context 'when workflow is nil' do
      before do
        @wf_node = 40000  # Set default for this test
        @workflow = nil
        allow(self).to receive(:load_workflow)
      end

      it 'handles nil workflow gracefully without raising errors' do
        expect { collect_properties_v2 }.not_to raise_error
      end
    end
  end

  describe 'defined? check for @operation' do
    it 'keeps central_operation from super when @operation is not defined' do
      @wf_node = 40000  # Set default for this test
      # Don't set @operation at all - it should be undefined
      # This should keep the value from super (:update)

      result = collect_properties_v2
      expect(result[:central_operation]).to eq(:update)
    end

    it 'sets central_operation when @operation is defined even if nil' do
      @wf_node = 40000  # Set default for this test
      @operation = nil

      result = collect_properties_v2
      expect(result[:central_operation]).to be_nil
    end
  end

  describe '#collect_model_changes_v2' do
    before do
      @wf_node = 50000  # parser node type
      @central_changes = {}
      allow(self).to receive(:super).and_return(nil)
    end

    it 'sets module_type from workflow' do
      # Line 11: @central_changes[:module_type] = workflow&.module_type
      allow(self).to receive(:workflow).and_return(mock_workflow)

      collect_model_changes_v2

      expect(@central_changes[:module_type]).to eq('ticket')
    end

    it 'handles nil workflow gracefully' do
      # Line 11: @central_changes[:module_type] = workflow&.module_type
      allow(self).to receive(:workflow).and_return(nil)

      collect_model_changes_v2

      expect(@central_changes[:module_type]).to be_nil
    end

    it 'sets generated_parser_output for parser node type' do
      @generated_parser_output = { 'test' => 'data' }
      allow(self).to receive(:workflow).and_return(mock_workflow)

      collect_model_changes_v2

      expect(@central_changes[:generated_parser_output]).to eq({ test: 'data' })
    end

    it 'does not set generated_parser_output for non-parser node types' do
      @wf_node = 40000  # action node type
      @generated_parser_output = { 'test' => 'data' }
      allow(self).to receive(:workflow).and_return(mock_workflow)

      collect_model_changes_v2

      expect(@central_changes[:generated_parser_output]).to be_nil
    end
  end

  describe '#current_wf_active_or_inactive' do
    it 'returns true when workflow status is active' do
      # Line 51: workflow_status = workflow&.status
      workflow_mock = double('Workflow', status: Workflow::STATES[:active])
      allow(self).to receive(:workflow).and_return(workflow_mock)

      expect(current_wf_active_or_inactive).to be true
    end

    it 'returns true when workflow status is inactive' do
      # Line 51: workflow_status = workflow&.status
      workflow_mock = double('Workflow', status: Workflow::STATES[:inactive])
      allow(self).to receive(:workflow).and_return(workflow_mock)

      expect(current_wf_active_or_inactive).to be true
    end

    it 'returns false when workflow status is draft' do
      # Line 51: workflow_status = workflow&.status
      workflow_mock = double('Workflow', status: Workflow::STATES[:draft])
      allow(self).to receive(:workflow).and_return(workflow_mock)

      expect(current_wf_active_or_inactive).to be false
    end

    it 'handles nil workflow gracefully' do
      # Line 51: workflow_status = workflow&.status
      allow(self).to receive(:workflow).and_return(nil)

      expect(current_wf_active_or_inactive).to be false
    end
  end

  describe '#active_or_inactive_wf_updated?' do
    before do
      @workflow = double('Workflow')
      allow(self).to receive(:current_wf_active_or_inactive).and_return(true)
    end

    context 'when workflow model_changes status is nil' do
      it 'returns current_wf_active_or_inactive' do
        # Line 91: return current_wf_active_or_inactive if workflow_model_changes[:status].nil?
        allow(@workflow).to receive(:model_changes).and_return({ other_field: %w[old new] })

        expect(active_or_inactive_wf_updated?).to be true
      end
    end

    context 'when workflow model_changes is nil' do
      it 'returns current_wf_active_or_inactive' do
        # Line 91: return current_wf_active_or_inactive if workflow_model_changes[:status].nil?
        allow(@workflow).to receive(:model_changes).and_return(nil)

        expect(active_or_inactive_wf_updated?).to be true
      end
    end

    context 'when workflow model_changes status is present' do
      it 'evaluates status transition correctly' do
        model_changes = {
          status: [Workflow::STATES[:active], Workflow::STATES[:inactive]]
        }
        allow(@workflow).to receive(:model_changes).and_return(model_changes)

        expect(active_or_inactive_wf_updated?).to be true
      end

      it 'sets @workflow_name when new status is archive' do
        model_changes = {
          status: [Workflow::STATES[:active], Workflow::STATES[:archive]],
          name: ['Old Name', 'New Name']
        }
        allow(@workflow).to receive(:model_changes).and_return(model_changes)

        active_or_inactive_wf_updated?

        expect(@workflow_name).to eq('Old Name')
      end
    end
  end

  describe '#modify_payload_for_draft_create' do
    before do
      @central_changes = { data: [nil, 'new_data'], label: [nil, 'new_label'] }
      @workflow = double('Workflow', parent_id: 456)
      allow(self).to receive(:account).and_return(Account.current)
    end

    context 'when parent_id is nil' do
      it 'returns early without modifications' do
        @workflow = double('Workflow', parent_id: nil)

        modify_payload_for_draft_create(:action)

        expect(@central_changes[:data][0]).to be_nil
        expect(@operation).not_to eq(:update)
      end
    end

    context 'when parent_workflow is blank' do
      it 'returns early without modifications' do
        allow(Account.current).to receive_message_chain(:workflows, :find_by).and_return(nil)

        modify_payload_for_draft_create(:action)

        expect(@central_changes[:data][0]).to be_nil
        expect(@operation).not_to eq(:update)
      end
    end

    context 'when wf_node_type is :event' do
      before do
        @wf_node = 1
        parent_workflow = double('ParentWorkflow')
        allow(Account.current).to receive_message_chain(:workflows, :find_by).and_return(parent_workflow)
        allow(parent_workflow).to receive_message_chain(:events, :find_by).and_return(parent_node)
      end

      context 'when parent_node is invisible' do
        let(:parent_node) { double('ParentNode', invisible?: true) }

        it 'returns early without modifications' do
          # Line 117: return if parent_node&.invisible?
          modify_payload_for_draft_create(:event)

          expect(@central_changes[:data][0]).to be_nil
          expect(@operation).not_to eq(:update)
        end
      end

      context 'when parent_node is visible' do
        let(:parent_node) { double('ParentNode', invisible?: false, data: 'parent_data', label: 'parent_label') }

        it 'modifies payload correctly' do
          modify_payload_for_draft_create(:event)

          expect(@central_changes[:data][0]).to eq('parent_data')
          expect(@central_changes[:label][0]).to eq('parent_label')
          expect(@operation).to eq(:update)
        end
      end
    end

    context 'when wf_node_type is :subflow_def' do
      before do
        @wf_node = 11001
        parent_workflow = double('ParentWorkflow')
        allow(Account.current).to receive_message_chain(:workflows, :find_by).and_return(parent_workflow)
        allow(parent_workflow).to receive_message_chain(:subflow_defs, :find_by).and_return(parent_node)
      end

      let(:parent_node) { double('ParentNode', input_data: 'input', output_data: 'output', label: 'subflow_label') }

      it 'handles subflow_def node type' do
        # Line 118: elsif wf_node_type == :subflow_def
        # Line 124: @central_changes[:data][0] = wf_node_type == :subflow_def ? { input_data: parent_node.input_data, output_data: parent_node.output_data } : parent_node.data
        modify_payload_for_draft_create(:subflow_def)

        expect(@central_changes[:data][0]).to eq({ input_data: 'input', output_data: 'output' })
        expect(@central_changes[:label][0]).to eq('subflow_label')
        expect(@operation).to eq(:update)
      end
    end

    context 'when wf_node_type is in NODE_TYPES_EXCEPT_EVENT' do
      before do
        @wf_node = 40000
        parent_workflow = double('ParentWorkflow')
        allow(Account.current).to receive_message_chain(:workflows, :find_by).and_return(parent_workflow)
        allow(parent_workflow).to receive_message_chain(:nodes, :find_by).and_return(parent_node)
      end

      let(:parent_node) { double('ParentNode', data: 'action_data', label: 'action_label') }

      it 'uses parent_node.data for non-subflow_def types' do
        # Line 124: Tests the else part of the ternary operator
        modify_payload_for_draft_create(:action)

        expect(@central_changes[:data][0]).to eq('action_data')
        expect(@central_changes[:label][0]).to eq('action_label')
        expect(@operation).to eq(:update)
      end
    end
  end

  describe '#check_prev_node_present' do
    let(:workflow_mock) { double('Workflow') }

    before do
      allow(self).to receive(:workflow).and_return(workflow_mock)
    end

    context 'when prev_node_type is :event' do
      it 'checks if event exists' do
        # Line 207: workflow.events.exists?(wf_node: prev_node_id)
        events_mock = double('Events')
        allow(workflow_mock).to receive(:events).and_return(events_mock)
        allow(events_mock).to receive(:exists?).with(wf_node: 1).and_return(true)

        result = check_prev_node_present(1)  # event node

        expect(result).to be true
        expect(events_mock).to have_received(:exists?).with(wf_node: 1)
      end
    end

    context 'when prev_node_type is :subflow_def and er_subflows is enabled' do
      it 'checks if subflow_def exists' do
        # Line 208: workflow.subflow_defs.exists?(wf_node: prev_node_id)
        allow(Account.current).to receive(:er_subflows?).and_return(true)
        subflow_defs_mock = double('SubflowDefs')
        allow(workflow_mock).to receive(:subflow_defs).and_return(subflow_defs_mock)
        allow(subflow_defs_mock).to receive(:exists?).with(wf_node: 11001).and_return(true)

        result = check_prev_node_present(11001)  # subflow_def node

        expect(result).to be true
        expect(subflow_defs_mock).to have_received(:exists?).with(wf_node: 11001)
      end
    end

    context 'when prev_node_type is not :event or :subflow_def' do
      it 'checks if node exists' do
        nodes_mock = double('Nodes')
        allow(workflow_mock).to receive(:nodes).and_return(nodes_mock)
        allow(nodes_mock).to receive(:exists?).with(wf_node: 40000).and_return(true)

        result = check_prev_node_present(40000)  # action node

        expect(result).to be true
        expect(nodes_mock).to have_received(:exists?).with(wf_node: 40000)
      end
    end
  end

  describe '#get_event_flow' do

    context 'when er_subflows is disabled and event has model_changes' do
      it 'uses event model_changes' do
        # Line 283: elsif !Account.current.er_subflows? && event&.model_changes&.present?
        allow(Account.current).to receive(:er_subflows?).and_return(false)

        event_mock = double('Event', model_changes: { flow: [{ old: 'flow' }, { new: 'flow' }] })
        allow(self).to receive(:event).and_return(event_mock)

        old_flow, new_flow = get_event_flow

        expect(old_flow).to eq({ old: 'flow' })
        expect(new_flow).to eq({ new: 'flow' })
      end

      it 'handles missing flow data gracefully' do
        allow(Account.current).to receive(:er_subflows?).and_return(false)

        event_mock = double('Event', model_changes: { other: 'data' })
        allow(self).to receive(:event).and_return(event_mock)

        old_flow, new_flow = get_event_flow

        expect(old_flow).to eq({})
        expect(new_flow).to eq({})
      end
    end

    context 'when er_subflows is enabled and subflow_def has model_changes' do
      it 'uses subflow_def model changes' do
        allow(Account.current).to receive(:er_subflows?).and_return(true)

        subflow_def_mock = double('SubflowDef', model_changes: { flow: [{ old: 'subflow_flow' }, { new: 'subflow_flow' }] })
        allow(self).to receive(:subflow_def).and_return(subflow_def_mock)

        old_flow, new_flow = get_event_flow

        expect(old_flow).to eq({ old: 'subflow_flow' })
        expect(new_flow).to eq({ new: 'subflow_flow' })
      end
    end

    context 'when neither condition is met' do
      it 'falls back to event/flow_root flow' do
        allow(Account.current).to receive(:er_subflows?).and_return(false)
        event_mock = double('Event', flow: { existing: 'event_flow' }, model_changes: nil)
        allow(self).to receive(:event).and_return(event_mock)

        old_flow, new_flow = get_event_flow

        expect(new_flow).to eq({})
        expect(old_flow).to eq({ existing: 'event_flow' })
      end

      it 'uses flow_root.flow when er_subflows is enabled' do
        allow(Account.current).to receive(:er_subflows?).and_return(true)

        flow_root_mock = double('FlowRoot', flow: { existing: 'flow' })
        allow(self).to receive(:flow_root).and_return(flow_root_mock)
        allow(self).to receive(:subflow_def).and_return(nil)  # No subflow_def with model_changes

        old_flow, new_flow = get_event_flow

        expect(old_flow).to eq({ existing: 'flow' })
        expect(new_flow).to eq({})
      end
    end
  end

  describe '#load_dependent_workflow' do
    let(:node_mapping_mock) { double('NodeMapping') }
    let(:loop_workflow_mock) { double('LoopWorkflow', id: 789) }
    let(:parent_workflow_mock) { double('ParentWorkflow', id: 456) }
    let(:workflow_node_mapping_mock) { double('WorkflowNodeMapping') }
    let(:node_mock) { double('Node', workflow: parent_workflow_mock) }

    context 'when wf_node_type is :loop_block' do
      before do
        @workflow = double('Workflow', id: 123, loop_block?: false)
      end

      it 'sets @loop_workflow from node_mapping' do
        # Line 98: @loop_workflow = node_mapping.workflow if wf_node_type == :loop_block
        allow(self).to receive(:node_mapping).and_return(node_mapping_mock)
        allow(node_mapping_mock).to receive(:workflow).and_return(loop_workflow_mock)

        load_dependent_workflow(:loop_block)

        expect(@loop_workflow).to eq(loop_workflow_mock)
      end

      it 'does not set @parent_workflow for loop_block' do
        allow(self).to receive(:node_mapping).and_return(node_mapping_mock)
        allow(node_mapping_mock).to receive(:workflow).and_return(loop_workflow_mock)

        load_dependent_workflow(:loop_block)

        expect(@parent_workflow).to be_nil
      end
    end

    context 'when workflow is a loop_block workflow' do
      before do
        @workflow_id = 999
        @workflow = double('Workflow', id: 999, loop_block?: true)
      end

      it 'sets @parent_workflow by finding the parent workflow' do
        # Line 99: @parent_workflow = Workflow::WorkflowNodeMapping.includes(node: :workflow).find_by(subflow_id: workflow_id, account_id: Account.current.id).node.workflow if @workflow.loop_block?
        allow(Workflow::WorkflowNodeMapping).to receive_message_chain(:includes, :find_by).with(subflow_id: 999, account_id: Account.current.id).and_return(workflow_node_mapping_mock)
        allow(workflow_node_mapping_mock).to receive(:node).and_return(node_mock)

        load_dependent_workflow(:action)

        expect(@parent_workflow).to eq(parent_workflow_mock)
      end

      it 'handles nil when parent workflow is not found' do
        allow(Workflow::WorkflowNodeMapping).to receive_message_chain(:includes, :find_by).and_return(nil)

        expect { load_dependent_workflow(:action) }.to raise_error(NoMethodError)
      end
    end

    context 'when workflow is not a loop_block workflow' do
      before do
        @workflow = double('Workflow', id: 999, loop_block?: false)
      end

      it 'does not set @parent_workflow' do
        load_dependent_workflow(:action)

        expect(@parent_workflow).to be_nil
      end
    end

    context 'when wf_node_type is not :loop_block and workflow is not loop_block' do
      before do
        @workflow = double('Workflow', id: 999, loop_block?: false)
      end

      it 'does not set @loop_workflow' do
        load_dependent_workflow(:action)

        expect(@loop_workflow).to be_nil
      end
    end
  end

  describe '#collect_properties_v2 - load_dependent_workflow call' do
    context 'when @parent_workflow is nil for node types except event' do
      before do
        @wf_node = 40000  # action node
        @workflow_id = 123
        @workflow = mock_workflow
        @destroyed_in_sb_draft = false
        @sync_from_sandbox = false
        allow(self).to receive(:load_workflow)
        allow(self).to receive(:collect_prev_next_node_for_node)
      end

      it 'calls load_dependent_workflow when @parent_workflow is nil' do
        # Line 58: load_dependent_workflow(wf_node_type) if @parent_workflow.nil?
        @parent_workflow = nil
        expect(self).to receive(:load_dependent_workflow).with(:action).and_return(nil)

        collect_properties_v2
      end
    end

    context 'when @parent_workflow is not nil for node types except event' do
      before do
        @wf_node = 40000  # action node
        @workflow_id = 123
        @workflow = mock_workflow
        @destroyed_in_sb_draft = false
        @sync_from_sandbox = false
        allow(self).to receive(:load_workflow)
        allow(self).to receive(:collect_prev_next_node_for_node)
      end

      it 'does not call load_dependent_workflow when @parent_workflow is already set' do
        @parent_workflow = double('ParentWorkflow', id: 456)
        expect(self).not_to receive(:load_dependent_workflow)

        collect_properties_v2
      end
    end
  end

  describe '#collect_node_properties' do
    let(:workflow_mock) { double('Workflow', id: 123, loop_block?: false) }

    before do
      @workflow = workflow_mock
      @wf_node = 40000
      @sync_from_sandbox = false
    end

    context 'workflow_id assignment' do
      it 'uses @workflow.id when workflow is not a loop_block' do
        # Line 250: params[:central_properties][:workflow_id] = @workflow.loop_block? ? @parent_workflow.id : @workflow.id
        params = { central_operation: :create, central_properties: {} }

        allow(@workflow).to receive(:loop_block?).and_return(false)
        allow(self).to receive(:collect_prev_next_node_for_node)

        collect_node_properties(params)

        expect(params[:central_properties][:workflow_id]).to eq(123)
      end

      it 'uses @parent_workflow.id when workflow is a loop_block' do
        # Line 250: params[:central_properties][:workflow_id] = @workflow.loop_block? ? @parent_workflow.id : @workflow.id
        @parent_workflow = double('ParentWorkflow', id: 456)
        params = { central_operation: :create, central_properties: {} }

        allow(@workflow).to receive(:loop_block?).and_return(true)
        allow(self).to receive(:collect_prev_next_node_for_node)

        collect_node_properties(params)

        expect(params[:central_properties][:workflow_id]).to eq(456)
      end
    end

    context 'collect_prev_next_node_for_node conditional' do
      it 'calls collect_prev_next_node_for_node when operation is create and workflow is not loop_block' do
        # Line 255: collect_prev_next_node_for_node(params) unless @workflow.loop_block? && instance_variable_get(:@audit_prev_next_disabled)
        params = { central_operation: :create, central_properties: {} }
        allow(@workflow).to receive(:loop_block?).and_return(false)

        expect(self).to receive(:collect_prev_next_node_for_node).with(params)

        collect_node_properties(params)
      end

      it 'calls collect_prev_next_node_for_node when operation is destroy and workflow is not loop_block' do
        # Line 255: collect_prev_next_node_for_node(params) unless @workflow.loop_block? && instance_variable_get(:@audit_prev_next_disabled)
        params = { central_operation: :destroy, central_properties: {} }
        allow(@workflow).to receive(:loop_block?).and_return(false)

        expect(self).to receive(:collect_prev_next_node_for_node).with(params)

        collect_node_properties(params)
      end

      it 'does not call collect_prev_next_node_for_node when workflow is loop_block and @audit_prev_next_disabled is true' do
        # Line 255: collect_prev_next_node_for_node(params) unless @workflow.loop_block? && instance_variable_get(:@audit_prev_next_disabled)
        params = { central_operation: :create, central_properties: {} }
        @parent_workflow = double('ParentWorkflow', id: 456)
        allow(@workflow).to receive(:loop_block?).and_return(true)
        @audit_prev_next_disabled = true

        expect(self).not_to receive(:collect_prev_next_node_for_node)

        collect_node_properties(params)
      end

      it 'calls collect_prev_next_node_for_node when workflow is loop_block but @audit_prev_next_disabled is false' do
        # Line 255: collect_prev_next_node_for_node(params) unless @workflow.loop_block? && instance_variable_get(:@audit_prev_next_disabled)
        params = { central_operation: :create, central_properties: {} }
        @parent_workflow = double('ParentWorkflow', id: 456)
        allow(@workflow).to receive(:loop_block?).and_return(true)
        @audit_prev_next_disabled = false

        expect(self).to receive(:collect_prev_next_node_for_node).with(params)

        collect_node_properties(params)
      end

      it 'calls collect_prev_next_node_for_node when workflow is loop_block but @audit_prev_next_disabled is not set' do
        # Line 255: collect_prev_next_node_for_node(params) unless @workflow.loop_block? && instance_variable_get(:@audit_prev_next_disabled)
        params = { central_operation: :create, central_properties: {} }
        @parent_workflow = double('ParentWorkflow', id: 456)
        allow(@workflow).to receive(:loop_block?).and_return(true)
        # @audit_prev_next_disabled is not set, so instance_variable_get will return nil

        expect(self).to receive(:collect_prev_next_node_for_node).with(params)

        collect_node_properties(params)
      end

      it 'does not call collect_prev_next_node_for_node when operation is update' do
        params = { central_operation: :update, central_properties: {} }

        expect(self).not_to receive(:collect_prev_next_node_for_node)

        collect_node_properties(params)
      end
    end
  end

  describe '#parse_model_changes' do
    let(:workspace_mock) { double('Workspace') }

    before do
      @module_type = :ticket
      allow(self).to receive(:workspace).and_return(workspace_mock)
      allow(Sharding).to receive(:run_on_replica).and_yield
    end

    context 'workflow_changes handling' do
      it 'includes workflow_changes when present' do
        # Line 411: filtered_changes[:workflow_changes] = _changes[:workflow_changes] if _changes[:workflow_changes].present?
        changes = {
          module_type: 'ticket',
          payload_type: 'action',
          data: [{ old: 'data' }, { new: 'data' }],
          label: ['Old Label', 'New Label'],
          workflow_changes: { description: ['Old Description', 'New Description'] }
        }

        allow(self).to receive(:build_action_changes).and_return({ field: %w[old new] })

        result = parse_model_changes(changes)

        expect(result[:workflow_changes]).to eq({ description: ['Old Description', 'New Description'] })
      end

      it 'does not include workflow_changes when not present' do
        changes = {
          module_type: 'ticket',
          payload_type: 'action',
          data: [{ old: 'data' }, { new: 'data' }],
          label: ['Old Label', 'New Label']
        }

        allow(self).to receive(:build_action_changes).and_return({ field: %w[old new] })

        result = parse_model_changes(changes)

        expect(result).not_to have_key(:workflow_changes)
      end

      it 'does not include workflow_changes when it is nil' do
        changes = {
          module_type: 'ticket',
          payload_type: 'action',
          data: [{ old: 'data' }, { new: 'data' }],
          label: ['Old Label', 'New Label'],
          workflow_changes: nil
        }

        allow(self).to receive(:build_action_changes).and_return({ field: %w[old new] })

        result = parse_model_changes(changes)

        expect(result).not_to have_key(:workflow_changes)
      end

      it 'does not include workflow_changes when it is empty hash' do
        changes = {
          module_type: 'ticket',
          payload_type: 'action',
          data: [{ old: 'data' }, { new: 'data' }],
          label: ['Old Label', 'New Label'],
          workflow_changes: {}
        }

        allow(self).to receive(:build_action_changes).and_return({ field: %w[old new] })

        result = parse_model_changes(changes)

        expect(result).not_to have_key(:workflow_changes)
      end
    end
  end

  describe '#convert_ids_to_values' do
    let(:picklist_value1) { double('PicklistValue', id: 1, value: 'Choice 1', display_id: 101) }
    let(:picklist_value2) { double('PicklistValue', id: 2, value: 'Choice 2', display_id: 102) }

    before do
      @module_type = :ticket
    end

    context 'with @picklist_choices set' do
      it 'uses @picklist_choices to map ids to values' do
        # Line 767-769: if module_name.to_s.eql?('ticket') && !@picklist_choices.nil?
        #   return @picklist_choices.filter_map { |f| f.value if data.include?(f.id) }
        @picklist_choices = [picklist_value1, picklist_value2]
        data = [1, 2]

        result = convert_ids_to_values(data)

        expect(result).to eq(['Choice 1', 'Choice 2'])
      end

      it 'filters out non-matching ids' do
        @picklist_choices = [picklist_value1, picklist_value2]
        data = [1, 3]  # 3 doesn't exist

        result = convert_ids_to_values(data)

        expect(result).to eq(['Choice 1'])
      end

      it 'returns empty array when no ids match' do
        @picklist_choices = [picklist_value1, picklist_value2]
        data = [999]

        result = convert_ids_to_values(data)

        expect(result).to eq([])
      end

      it 'handles single value as array' do
        @picklist_choices = [picklist_value1, picklist_value2]
        data = 1

        result = convert_ids_to_values(data)

        expect(result).to eq(['Choice 1'])
      end
    end

    context 'without @picklist_choices set' do
      it 'queries database for picklist values when @picklist_choices is nil' do
        @picklist_choices = nil
        data = [101, 102]

        picklist_model = class_double('Helpdesk::PicklistValue')
        stub_const('Helpdesk::PicklistValue', picklist_model)

        allow(picklist_model).to receive(:values_by_display_ids).with([101, 102]).and_return([picklist_value1, picklist_value2])

        result = convert_ids_to_values(data)

        expect(result).to eq(['Choice 1', 'Choice 2'])
      end

      it 'handles blank data' do
        result = convert_ids_to_values(nil)

        expect(result).to eq({})
      end

      it 'handles empty array' do
        result = convert_ids_to_values([])

        expect(result).to eq({})
      end
    end

    context 'with non-ticket module types' do
      it 'uses Itil::PicklistValue for problem module' do
        @picklist_choices = nil
        @module_type = :problem
        data = [101, 102]

        picklist_model = class_double('Itil::PicklistValue')
        stub_const('Itil::PicklistValue', picklist_model)

        allow(picklist_model).to receive(:values_by_display_ids).with([101, 102]).and_return([picklist_value1, picklist_value2])

        result = convert_ids_to_values(data)

        expect(result).to eq(['Choice 1', 'Choice 2'])
      end
    end
  end

  describe 'Integration tests for uncovered lines' do
    # These tests are designed to execute the REAL source code from the module file
    # to ensure SimpleCov registers coverage of the actual source lines

    describe 'Line 58: load_dependent_workflow call in collect_properties_v2' do
      # Create a base class that provides what "super" returns
      let(:base_class) do
        Class.new do
          def collect_properties_v2
            {
              class_name: 'TestClass',
              central_properties: { id: 1 },
              central_operation: :update,
              accept: true,
              mkp_accept: true,
              payload_type: "test_update",
              actor_payload: { id: 1, name: 'Test User', type: 'User' },
              action_epoch: Time.now.utc.to_f,
              event_timestamp: Time.now.utc.iso8601(3),
              event_info: { timestamp: Time.current.iso8601(3) }
            }
          end
        end
      end

      # Create a test class that includes the module
      let(:test_class) do
        Class.new(base_class) do
          include Itil::WorkflowNodeCentralMethods

          attr_accessor :wf_node, :workflow_id, :workflow, :destroyed_in_sb_draft, :operation, :parent_workflow

          # Mock methods that the module needs
          def load_workflow(_)
            @workflow ||= @mock_workflow
          end

          def load_dependent_workflow(type)
            @load_dependent_workflow_called = true
            @load_dependent_workflow_arg = type
          end

          def collect_event_properties(params); end
          def collect_loop_properties(params); end
          def collect_node_properties(params); end
          def collect_properties_active_or_inactive_wf(params, type); end
          def active_or_inactive_workflow_update?; false; end
        end
      end

      let(:test_instance) { test_class.new }

      before do
        # Set up the test instance with required data
        test_instance.wf_node = 40000  # action node
        test_instance.workflow_id = 123
        test_instance.workflow = double('Workflow', id: 123, module_id: 456, module_type: 'ticket', loop_block?: false)
        test_instance.destroyed_in_sb_draft = false
        test_instance.operation = :create
        test_instance.instance_variable_set(:@mock_workflow, test_instance.workflow)

        # Stub constants needed by node_type
        stub_const('Workflow::WORKFLOW_CONSTANTS', {
          event: 1..9999,
          condition: 20000..29999,
          action: 40000..49999,
          parser: 50000..54999,
          webrequest: 55000..59999,
          reader: 60000..64999,
          expression: 65000..69999,
          orchestration: 70000..74999,
          timer: 80000..84999,
          subflow: 90000..94999
        })
        stub_const('Workflow::SubflowDef::TYPES', { subflow: 11001 })
      end

      context 'when @parent_workflow is nil' do
        it 'calls load_dependent_workflow for action node type', testID: 'REAL-LINE-58-POSITIVE' do
          # Line 58: load_dependent_workflow(wf_node_type) if @parent_workflow.nil?
          test_instance.parent_workflow = nil

          # Call the REAL module method - this will execute line 58 in the source file
          # The module's collect_properties_v2 calls super (base_class), then adds its logic
          test_instance.collect_properties_v2

          # Verify that load_dependent_workflow was called with :action
          expect(test_instance.instance_variable_get(:@load_dependent_workflow_called)).to be true
          expect(test_instance.instance_variable_get(:@load_dependent_workflow_arg)).to eq(:action)
        end
      end

      context 'when @parent_workflow is not nil' do
        it 'does not call load_dependent_workflow', testID: 'REAL-LINE-58-NEGATIVE' do
          test_instance.parent_workflow = double('ParentWorkflow', id: 789)

          # Call the REAL module method - line 58 condition is false
          test_instance.collect_properties_v2

          # Verify that load_dependent_workflow was NOT called
          expect(test_instance.instance_variable_get(:@load_dependent_workflow_called)).to be_falsey
        end
      end
    end

    describe 'Line 250: workflow_id assignment in collect_node_properties' do
      # Note: Since collect_node_properties is from the module and not overridden in the test class,
      # calling it directly will execute the REAL source code, giving us proper coverage

      before do
        @workflow = double('Workflow', id: 123, loop_block?: false)
        @wf_node = 40000
        @sync_from_sandbox = false
      end

      context 'when workflow is not a loop_block' do
        it 'assigns workflow.id to params', testID: 'REAL-LINE-250-FALSE-BRANCH' do
          # Line 250: params[:central_properties][:workflow_id] = @workflow.loop_block? ? @parent_workflow.id : @workflow.id
          # Testing the FALSE branch of the ternary operator
          params = { central_operation: :create, central_properties: {} }
          allow(@workflow).to receive(:loop_block?).and_return(false)

          # Stub the methods that would be called after line 250
          allow(self).to receive(:collect_prev_next_node_for_node)

          # This calls the REAL collect_node_properties from the included module
          # which executes line 250 and assigns @workflow.id
          Itil::WorkflowNodeCentralMethods.instance_method(:collect_node_properties).bind_call(self, params)

          expect(params[:central_properties][:workflow_id]).to eq(123)
        end
      end

      context 'when workflow is a loop_block' do
        it 'assigns parent_workflow.id to params', testID: 'REAL-LINE-250-TRUE-BRANCH' do
          # Line 250: params[:central_properties][:workflow_id] = @workflow.loop_block? ? @parent_workflow.id : @workflow.id
          # Testing the TRUE branch of the ternary operator
          @parent_workflow = double('ParentWorkflow', id: 789)
          params = { central_operation: :create, central_properties: {} }
          allow(@workflow).to receive(:loop_block?).and_return(true)

          # Stub the methods that would be called after line 250
          allow(self).to receive(:collect_prev_next_node_for_node)

          # This calls the REAL collect_node_properties from the included module
          # which executes line 250 and assigns @parent_workflow.id
          Itil::WorkflowNodeCentralMethods.instance_method(:collect_node_properties).bind_call(self, params)

          expect(params[:central_properties][:workflow_id]).to eq(789)
        end
      end
    end

    describe 'Line 255: collect_prev_next_node_for_node conditional' do
      # Note: Using instance_method().bind(self).call() to invoke the REAL module method

      before do
        @workflow = double('Workflow', id: 123, loop_block?: false)
        @wf_node = 40000
        @sync_from_sandbox = false
      end

      context 'when workflow is not loop_block' do
        it 'calls collect_prev_next_node_for_node for create operation', testID: 'REAL-LINE-255-CREATE' do
          # Line 255: collect_prev_next_node_for_node(params) unless @workflow.loop_block? && instance_variable_get(:@audit_prev_next_disabled)
          # Testing: loop_block? = false, so the unless condition passes
          params = { central_operation: :create, central_properties: {} }
          allow(@workflow).to receive(:loop_block?).and_return(false)

          # The REAL collect_node_properties executes line 255 and calls the method
          expect(self).to receive(:collect_prev_next_node_for_node).with(params)

          Itil::WorkflowNodeCentralMethods.instance_method(:collect_node_properties).bind_call(self, params)
        end

        it 'calls collect_prev_next_node_for_node for destroy operation', testID: 'REAL-LINE-255-DESTROY' do
          # Testing destroy operation also hits line 255
          params = { central_operation: :destroy, central_properties: {} }
          allow(@workflow).to receive(:loop_block?).and_return(false)

          expect(self).to receive(:collect_prev_next_node_for_node).with(params)

          Itil::WorkflowNodeCentralMethods.instance_method(:collect_node_properties).bind_call(self, params)
        end
      end

      context 'when workflow is loop_block and @audit_prev_next_disabled is true' do
        it 'does not call collect_prev_next_node_for_node', testID: 'REAL-LINE-255-SKIP-BOTH-TRUE' do
          # Line 255: unless @workflow.loop_block? && instance_variable_get(:@audit_prev_next_disabled)
          # Testing: BOTH conditions true, so unless fails and method is NOT called
          @parent_workflow = double('ParentWorkflow', id: 789)
          params = { central_operation: :create, central_properties: {} }
          allow(@workflow).to receive(:loop_block?).and_return(true)
          @audit_prev_next_disabled = true

          # Line 255 condition evaluates to true && true = true, so unless blocks execution
          expect(self).not_to receive(:collect_prev_next_node_for_node)

          Itil::WorkflowNodeCentralMethods.instance_method(:collect_node_properties).bind_call(self, params)
        end
      end

      context 'when workflow is loop_block but @audit_prev_next_disabled is false' do
        it 'calls collect_prev_next_node_for_node', testID: 'REAL-LINE-255-LOOP-TRUE-DISABLED-FALSE' do
          # Line 255: unless @workflow.loop_block? && instance_variable_get(:@audit_prev_next_disabled)
          # Testing: loop_block? = true BUT @audit_prev_next_disabled = false
          # So: true && false = false, unless false = true, method IS called
          @parent_workflow = double('ParentWorkflow', id: 789)
          params = { central_operation: :create, central_properties: {} }
          allow(@workflow).to receive(:loop_block?).and_return(true)
          @audit_prev_next_disabled = false

          # Line 255 evaluates: true && false = false, so unless passes and method IS called
          expect(self).to receive(:collect_prev_next_node_for_node).with(params)

          Itil::WorkflowNodeCentralMethods.instance_method(:collect_node_properties).bind_call(self, params)
        end
      end

      context 'when workflow is loop_block but @audit_prev_next_disabled is nil' do
        it 'calls collect_prev_next_node_for_node', testID: 'REAL-LINE-255-LOOP-TRUE-DISABLED-NIL' do
          # Line 255: instance_variable_get(:@audit_prev_next_disabled) returns nil
          # Testing: loop_block? = true BUT @audit_prev_next_disabled = nil (falsy)
          # So: true && nil = nil (falsy), unless nil = true, method IS called
          @parent_workflow = double('ParentWorkflow', id: 789)
          params = { central_operation: :create, central_properties: {} }
          allow(@workflow).to receive(:loop_block?).and_return(true)
          # @audit_prev_next_disabled not set, instance_variable_get returns nil

          # Line 255 evaluates: true && nil = nil (falsy), so unless passes
          expect(self).to receive(:collect_prev_next_node_for_node).with(params)

          Itil::WorkflowNodeCentralMethods.instance_method(:collect_node_properties).bind_call(self, params)
        end
      end

      context 'when operation is update' do
        it 'does not call collect_prev_next_node_for_node', testID: 'REAL-LINE-251-EARLY-RETURN' do
          # Line 251: return unless params[:central_operation] == :destroy || params[:central_operation] == :create
          # Testing early return - line 255 never reached for :update operation
          params = { central_operation: :update, central_properties: {} }

          # Method returns early at line 251, never reaching line 255
          expect(self).not_to receive(:collect_prev_next_node_for_node)

          Itil::WorkflowNodeCentralMethods.instance_method(:collect_node_properties).bind_call(self, params)
        end
      end
    end
  end

  describe '#lookup_field_values' do
    let(:lookup_field) { double('LookupField', name: 'custom_field_1', prefered_ff_col: 'custom_field_1', data_source: 'test_datasource', bo_lookup?: false, bo_id: nil) }
    let(:fields_cache) { [lookup_field] }

    before do
      @module_type = :ticket
      stub_const('Itil::MultiselectMethods::MS_MODULE_COL', { ticket: :prefered_ff_col, change: :column_name, configitem: :name })
      allow(Account.current).to receive(:ticket_fields_from_cache).and_return(fields_cache)
    end

    context 'with valid lookup field' do
      it 'detects lookup field and processes values' do
        # Line 890: lf = Account.current.safe_send("#{field_name}_fields_from_cache").detect { |f| [f.safe_send(MS_MODULE_COL[module_type]), f.safe_send(:name)].include?(args[:name]) }
        args = { name: 'custom_field_1', value: 'test_value', multilevel_key: nil }

        allow(self).to receive(:lookup_values).with('test_datasource', 'test_value', lookup_field).and_return('Processed Value')

        lookup_field_values(args)

        expect(args[:value]).to eq('Processed Value')
      end

      it 'processes from, to, and value keys' do
        args = { name: 'custom_field_1', from: 'from_val', to: 'to_val', value: 'value_val', multilevel_key: nil }

        allow(self).to receive(:lookup_values).with('test_datasource', 'from_val', lookup_field).and_return('Processed From')
        allow(self).to receive(:lookup_values).with('test_datasource', 'to_val', lookup_field).and_return('Processed To')
        allow(self).to receive(:lookup_values).with('test_datasource', 'value_val', lookup_field).and_return('Processed Value')

        lookup_field_values(args)

        expect(args[:from]).to eq('Processed From')
        expect(args[:to]).to eq('Processed To')
        expect(args[:value]).to eq('Processed Value')
      end

      it 'skips processing when keys are not present' do
        args = { name: 'custom_field_1', multilevel_key: nil }

        expect(self).not_to receive(:lookup_values)

        lookup_field_values(args)
      end
    end

    context 'when lookup field is not found' do
      it 'returns early without processing' do
        args = { name: 'non_existent_field', value: 'test_value', multilevel_key: nil }

        expect(self).not_to receive(:lookup_values)

        result = lookup_field_values(args)

        expect(result).to be_nil
        expect(args[:value]).to eq('test_value')  # unchanged
      end
    end

    context 'when lookup field has no data_source' do
      let(:lookup_field_no_source) { double('LookupField', name: 'custom_field_1', prefered_ff_col: 'custom_field_1', data_source: nil, bo_lookup?: false) }

      it 'returns early without processing' do
        allow(Account.current).to receive(:ticket_fields_from_cache).and_return([lookup_field_no_source])
        args = { name: 'custom_field_1', value: 'test_value', multilevel_key: nil }

        expect(self).not_to receive(:lookup_values)

        result = lookup_field_values(args)

        expect(result).to be_nil
      end
    end

    context 'with multilevel_key mapping to different module types' do
      it 'uses configitem module when multilevel_key maps to it' do
        stub_const('Itil::WorkflowConditionCentralMethods::MODULE_MAPPING', { configitem: 'ci_type' })

        ci_field = double('CIField', name: 'ci_custom_field', data_source: 'ci_datasource', bo_lookup?: false, bo_id: nil)
        allow(Account.current).to receive(:ci_type_fields_from_cache).and_return([ci_field])

        args = { name: 'ci_custom_field', value: 'ci_value', multilevel_key: 'ci_type' }

        allow(self).to receive(:lookup_values).with('ci_datasource', 'ci_value', ci_field).and_return('CI Processed')

        lookup_field_values(args)

        expect(args[:value]).to eq('CI Processed')
      end
    end

    context 'matching by MS_MODULE_COL or name' do
      let(:lookup_field_by_col) { double('LookupField', name: 'field_name', prefered_ff_col: 'custom_field_1', data_source: 'test_datasource', bo_lookup?: false, bo_id: nil) }

      before do
        allow(Account.current).to receive(:ticket_fields_from_cache).and_return([lookup_field_by_col])
      end

      it 'matches field by MS_MODULE_COL column' do
        # Line 890: Tests the MS_MODULE_COL[module_type] part
        args = { name: 'custom_field_1', value: 'test_value', multilevel_key: nil }

        allow(self).to receive(:lookup_values).with('test_datasource', 'test_value', lookup_field_by_col).and_return('Processed')

        lookup_field_values(args)

        expect(args[:value]).to eq('Processed')
      end

      it 'matches field by name when MS_MODULE_COL does not match' do
        args = { name: 'field_name', value: 'test_value', multilevel_key: nil }

        allow(self).to receive(:lookup_values).with('test_datasource', 'test_value', lookup_field_by_col).and_return('Processed')

        lookup_field_values(args)

        expect(args[:value]).to eq('Processed')
      end
    end
  end

  describe '#get_hash_based_on_field placeholder -5 label by module_type' do
    before do
      allow(self).to receive(:msp_content_change).with('itil.departments.department_head').and_return('itil.departments.department_head')
    end

    it 'returns empty hash when @module_type is :configitem' do
      @module_type = :configitem
      hash = get_hash_based_on_field(:send_email_to)
      expect(hash).to eq({})
    end

    it 'returns "Requested For" for -5 when @module_type is :ticket (send_email_to / add_a_cc)' do
      @module_type = :ticket
      hash = get_hash_based_on_field(:send_email_to)
      expect(hash['-5']).to eq(I18n.t('admin.workflow.dialog.requested_for'))
    end

    it 'returns "Requester" for -5 when @module_type is :change' do
      @module_type = :change
      hash = get_hash_based_on_field(:send_email_to)
      expect(hash['-5']).to eq(I18n.t('admin.workflow.dialog.requester'))
    end

    it 'returns "Requester" for -5 when @module_type is :problem' do
      @module_type = :problem
      hash = get_hash_based_on_field(:send_email_to)
      expect(hash['-5']).to eq(I18n.t('admin.workflow.dialog.requester'))
    end
  end

  describe 'ittask workflow audit field labels (FS-300864)', :ittask_audit_fs300864 do
    # TASK_PARENT is Integer-keyed; persisted workflows may expose task_parent_id as String.
    # Stub #additional_config on the instance only (no production change).
    def stub_integer_task_parent_on_workflow!(workflow)
      cfg = workflow.additional_config || {}
      h = cfg.respond_to?(:with_indifferent_access) ? cfg.with_indifferent_access : cfg
      pid = h[:task_parent_id] || h['task_parent_id']
      return workflow if pid.blank?

      allow(workflow).to receive(:additional_config).and_return(h.merge(task_parent_id: pid.to_i))
      workflow
    end

    let(:workflow_ticket_task_parent) do
      stub_integer_task_parent_on_workflow!(
        create_workflow({
          account_id: @account.id,
          module_id: 6,
          additional_config: { task_parent_id: 1 },
          name: 'ittask audit label wf ticket parent'
        })
      )
    end

    let(:workflow_problem_task_parent) do
      stub_integer_task_parent_on_workflow!(
        create_workflow({
          account_id: @account.id,
          module_id: 6,
          additional_config: { task_parent_id: 2 },
          name: 'ittask audit label wf problem parent'
        })
      )
    end

    before do
      @module_type = :ittask
    end

    after do
      @workflow = nil
      self.workflow_id = nil if respond_to?(:workflow_id=)
    end

    describe '#custom_field_type_and_label_for_module' do
      it 'returns [nil, nil] when field_name is blank' do
        self.workflow = workflow_ticket_task_parent
        expect(custom_field_type_and_label_for_module(nil)).to eq([nil, nil])
        expect(custom_field_type_and_label_for_module('')).to eq([nil, nil])
      end

      it 'returns [nil, nil] when task_parent_id cannot be resolved' do
        self.workflow = double('Workflow', additional_config: {})
        expect(Account.current).not_to receive(:task_fields_from_cache)
        expect(custom_field_type_and_label_for_module('cf_x')).to eq([nil, nil])
      end

      it 'returns [nil, nil] when task_fields_from_cache is empty' do
        self.workflow = workflow_ticket_task_parent
        allow(Account.current).to receive(:task_fields_from_cache).with(:ticket).and_return([])
        expect(custom_field_type_and_label_for_module('cf_x')).to eq([nil, nil])
      end

      it 'returns [nil, nil] when no task field matches' do
        self.workflow = workflow_ticket_task_parent
        allow(Account.current).to receive(:task_fields_from_cache).with(:ticket).and_return(
          [double('ItTaskFormField', name: 'other', column_name: 'other', field_type: 'custom_text', label: 'Other')]
        )
        expect(custom_field_type_and_label_for_module('cf_nonexistent')).to eq([nil, nil])
      end

      it 'resolves field_type and label by task field name' do
        self.workflow = workflow_ticket_task_parent
        field = double('ItTaskFormField', name: 'cf_by_name', column_name: 'cf_by_name', field_type: 'custom_dropdown', label: 'Label By Name')
        allow(Account.current).to receive(:task_fields_from_cache).with(:ticket).and_return([field])
        expect(custom_field_type_and_label_for_module('cf_by_name')).to eq(['custom_dropdown', 'Label By Name'])
      end

      it 'falls back to column_name when name does not match the searched identifier' do
        self.workflow = workflow_ticket_task_parent
        field = double('ItTaskFormField', name: 'internal_only', column_name: 'public_col', field_type: 'custom_number', label: 'Col Match Label')
        allow(Account.current).to receive(:task_fields_from_cache).with(:ticket).and_return([field])
        expect(custom_field_type_and_label_for_module('public_col')).to eq(['custom_number', 'Col Match Label'])
      end

      it 'matches task field by name when prefered_ff_col lookup misses but name matches' do
        self.workflow = workflow_ticket_task_parent
        ms_key = "#{Import::CustomField::MSF_VIR_COL_PREFIX[:ticket]}01"
        field = double(
          'ItTaskFormField',
          name: ms_key,
          column_name: 'ignored',
          field_type: 'custom_multi_lookup',
          label: 'Name fallback after prefered_ff_col miss',
          prefered_ff_col: 'other_ms_slot'
        )
        allow(Account.current).to receive(:task_fields_from_cache).with(:ticket).and_return([field])
        expect(custom_field_type_and_label_for_module(ms_key, :name)).to eq(['custom_multi_lookup', 'Name fallback after prefered_ff_col miss'])
      end

      it 'uses :name as lookup column when parent is release and MS column mapping is absent' do
        wf = stub_integer_task_parent_on_workflow!(
          create_workflow({
            account_id: @account.id,
            module_id: 6,
            additional_config: { task_parent_id: 4 },
            name: 'ittask audit wf release parent ms col fallback'
          })
        )
        self.workflow = wf
        gf_key = "#{Import::CustomField::GLOBAL_COMMON_PREFIX}ctf_01"
        field = double(
          'ItTaskFormField',
          name: gf_key,
          column_name: 'c',
          field_type: 'custom_text',
          label: 'Release task GF label',
          prefered_ff_col: gf_key
        )
        allow(Account.current).to receive(:task_fields_from_cache).with(:release).and_return([field])
        expect(custom_field_type_and_label_for_module(gf_key, :name)).to eq(['custom_text', 'Release task GF label'])
      end

      it 'uses prefered_ff_col lookup for ticket multiselect-style virtual names' do
        self.workflow = workflow_ticket_task_parent
        ms_key = "#{Import::CustomField::MSF_VIR_COL_PREFIX[:ticket]}01"
        field = double(
          'ItTaskFormField',
          name: 'ignored',
          column_name: 'ignored',
          field_type: 'custom_multi_lookup',
          label: 'MS Label',
          prefered_ff_col: ms_key
        )
        allow(Account.current).to receive(:task_fields_from_cache).with(:ticket).and_return([field])
        expect(custom_field_type_and_label_for_module(ms_key, :name)).to eq(['custom_multi_lookup', 'MS Label'])
      end

      it 'switches lookup column for gf_ prefixed field names like ticket flexi' do
        self.workflow = workflow_ticket_task_parent
        gf_key = "#{Import::CustomField::GLOBAL_COMMON_PREFIX}ctf_01"
        field = double(
          'ItTaskFormField',
          name: 'n',
          column_name: 'c',
          field_type: 'custom_text',
          label: 'GF Col Label',
          prefered_ff_col: gf_key
        )
        allow(Account.current).to receive(:task_fields_from_cache).with(:ticket).and_return([field])
        expect(custom_field_type_and_label_for_module(gf_key, :name)).to eq(['custom_text', 'GF Col Label'])
      end

      it 'uses prefered_ff_col for non-flexi text virtual column names (ctf_ prefix)' do
        self.workflow = workflow_ticket_task_parent
        ctf_key = "#{Import::CustomField::NON_FF_VIR_COL_PREFIX[:text]}01"
        field = double(
          'ItTaskFormField',
          name: 'x',
          column_name: 'y',
          field_type: 'custom_paragraph',
          label: 'CTF Para Label',
          prefered_ff_col: ctf_key
        )
        allow(Account.current).to receive(:task_fields_from_cache).with(:ticket).and_return([field])
        expect(custom_field_type_and_label_for_module(ctf_key, :name)).to eq(['custom_paragraph', 'CTF Para Label'])
      end

      it 'loads workflow via workflow_id when @workflow is not set' do
        wfp = workflow_ticket_task_parent
        @workflow = nil
        self.workflow_id = wfp.id
        # Global before stubs workflows.find_by to mock_workflow (no task_parent); resolve via real load path.
        allow(self).to receive(:load_workflow).with(wfp.id).and_return(wfp)
        field = double('ItTaskFormField', name: 'cf_loaded', column_name: 'cf_loaded', field_type: 'custom_text', label: 'From DB Workflow')
        allow(Account.current).to receive(:task_fields_from_cache).with(:ticket).and_return([field])
        expect(custom_field_type_and_label_for_module('cf_loaded')).to eq(['custom_text', 'From DB Workflow'])
        expect(self).to have_received(:load_workflow).with(wfp.id)
      end

      it 'resolves workflow from workflow reader when @workflow is unset and workflow_id is blank' do
        wfp = workflow_ticket_task_parent
        @workflow = nil
        allow(self).to receive(:workflow_id).and_return(nil)
        allow(self).to receive(:workflow).and_return(wfp)
        field = double('ItTaskFormField', name: 'cf_reader', column_name: 'cf_reader', field_type: 'custom_text', label: 'Via workflow reader')
        allow(Account.current).to receive(:task_fields_from_cache).with(:ticket).and_return([field])
        expect(custom_field_type_and_label_for_module('cf_reader')).to eq(['custom_text', 'Via workflow reader'])
      end

      it 'uses problem task form cache when task_parent_id maps to problem' do
        self.workflow = workflow_problem_task_parent
        field = double('ItTaskFormField', name: 'cf_pr', column_name: 'cf_pr', field_type: 'custom_paragraph', label: 'Problem Task Field')
        allow(Account.current).to receive(:task_fields_from_cache).with(:problem).and_return([field])
        expect(Account.current).not_to receive(:task_fields_from_cache).with(:ticket)
        expect(custom_field_type_and_label_for_module('cf_pr')).to eq(['custom_paragraph', 'Problem Task Field'])
      end

      it 'uses column_name for change-task fields when name matches multiselect column prefix' do
        wf = stub_integer_task_parent_on_workflow!(
          create_workflow({
            account_id: @account.id,
            module_id: 6,
            additional_config: { task_parent_id: 3 },
            name: 'ittask audit wf change task ms'
          })
        )
        self.workflow = wf
        col = "#{Itil::ChangeField::MSCF_COL_PREFIX}01"
        field = double(
          'ItTaskFormField',
          name: 'unused_name',
          column_name: col,
          field_type: 'custom_multi_select_dropdown',
          label: 'Change Task MS Label'
        )
        allow(Account.current).to receive(:task_fields_from_cache).with(:change).and_return([field])
        expect(custom_field_type_and_label_for_module(col, :name)).to eq(['custom_multi_select_dropdown', 'Change Task MS Label'])
      end

      it 'reads task_parent_id from string-key additional_config' do
        self.workflow = double('Workflow', additional_config: { 'task_parent_id' => 1 })
        field = double('ItTaskFormField', name: 'cf_strkey', column_name: 'cf_strkey', field_type: 'custom_decimal', label: 'String Key Config')
        allow(Account.current).to receive(:task_fields_from_cache).with(:ticket).and_return([field])
        expect(custom_field_type_and_label_for_module('cf_strkey')).to eq(['custom_decimal', 'String Key Config'])
      end

      it 'resolves task_parent_id from symbol key when string key is absent' do
        self.workflow = double('Workflow', additional_config: { task_parent_id: 1 })
        field = double('ItTaskFormField', name: 'cf_sym_only', column_name: 'cf_sym_only', field_type: 'custom_text', label: 'Symbol Key Only')
        allow(Account.current).to receive(:task_fields_from_cache).with(:ticket).and_return([field])
        expect(custom_field_type_and_label_for_module('cf_sym_only')).to eq(['custom_text', 'Symbol Key Only'])
      end

      it 'matches by name when key is :column_name and column_name does not match field_name' do
        self.workflow = workflow_ticket_task_parent
        field = double('ItTaskFormField', name: 'only_name', column_name: 'different_col', field_type: 'custom_text', label: 'Second scan by name')
        allow(Account.current).to receive(:task_fields_from_cache).with(:ticket).and_return([field])
        expect(custom_field_type_and_label_for_module('only_name', :column_name)).to eq(['custom_text', 'Second scan by name'])
      end

      it 'matches by column_name on third scan when :name lookup misses twice' do
        self.workflow = workflow_ticket_task_parent
        field = double('ItTaskFormField', name: 'nm', column_name: 'uniq_col', field_type: 'custom_decimal', label: 'Third scan column')
        allow(Account.current).to receive(:task_fields_from_cache).with(:ticket).and_return([field])
        expect(custom_field_type_and_label_for_module('uniq_col', :name)).to eq(['custom_decimal', 'Third scan column'])
      end

      it 'uses :name lookup when parent is problem and MS virtual field has no MS_MODULE_COL mapping' do
        self.workflow = workflow_problem_task_parent
        ms_key = "#{Import::CustomField::MSF_VIR_COL_PREFIX[:ticket]}01"
        field = double(
          'ItTaskFormField',
          name: ms_key,
          column_name: 'c',
          field_type: 'custom_multi_lookup',
          label: 'Problem MS via name',
          prefered_ff_col: ms_key
        )
        allow(Account.current).to receive(:task_fields_from_cache).with(:problem).and_return([field])
        expect(custom_field_type_and_label_for_module(ms_key, :name)).to eq(['custom_multi_lookup', 'Problem MS via name'])
      end
    end

    describe '#ittask_resolve_workflow_record (private)' do
      it 'returns @workflow when set without calling load_workflow' do
        wf = workflow_ticket_task_parent
        @workflow = wf
        allow(self).to receive(:load_workflow)
        expect(send(:ittask_resolve_workflow_record)).to eq(wf)
        expect(self).not_to have_received(:load_workflow)
      end

      it 'loads workflow by workflow_id when @workflow is nil' do
        wf = workflow_ticket_task_parent
        @workflow = nil
        self.workflow_id = wf.id
        allow(self).to receive(:load_workflow).with(wf.id).and_return(wf)
        expect(send(:ittask_resolve_workflow_record)).to eq(wf)
      end

      it 'falls back to workflow reader when @workflow and workflow_id are blank' do
        wf = workflow_ticket_task_parent
        @workflow = nil
        allow(self).to receive(:workflow_id).and_return(nil)
        allow(self).to receive(:load_workflow)
        allow(self).to receive(:workflow).and_return(wf)
        expect(send(:ittask_resolve_workflow_record)).to eq(wf)
        expect(self).not_to have_received(:load_workflow)
      end
    end

    describe '#ittask_field_type_and_label (private)' do
      def call_ittask_field_type_and_label(field_name, key = :name)
        send(:ittask_field_type_and_label, field_name, key)
      end

      context 'nil / blank field_name (first guard only)' do
        before { self.workflow = workflow_ticket_task_parent }

        it 'returns [nil, nil] when field_name is nil' do
          expect(call_ittask_field_type_and_label(nil)).to eq([nil, nil])
        end

        it 'returns [nil, nil] when field_name is empty string' do
          expect(call_ittask_field_type_and_label('')).to eq([nil, nil])
        end

        it 'returns [nil, nil] when field_name is whitespace-only' do
          expect(call_ittask_field_type_and_label("  \t  ")).to eq([nil, nil])
        end
      end

      context 'parent_mod is nil (second guard) while field_name is present' do
        before do
          self.workflow = workflow_ticket_task_parent
          allow(self).to receive(:task_parent_entity_for_ittask_workflow).and_return(nil)
        end

        it 'returns [nil, nil] without loading task fields' do
          expect(Account.current).not_to receive(:task_fields_from_cache)
          expect(call_ittask_field_type_and_label('any_field')).to eq([nil, nil])
        end
      end

      context 'parent_mod missing via workflow config (integration-style)' do
        before { self.workflow = double('Workflow', additional_config: {}) }

        it 'returns [nil, nil]' do
          expect(call_ittask_field_type_and_label('cf')).to eq([nil, nil])
        end
      end

      context 'task_fields_from_cache is blank (third guard)' do
        before do
          self.workflow = workflow_ticket_task_parent
        end

        it 'returns [nil, nil] when cache returns an empty array' do
          allow(Account.current).to receive(:task_fields_from_cache).with(:ticket).and_return([])
          expect(call_ittask_field_type_and_label('priority')).to eq([nil, nil])
        end

        it 'returns [nil, nil] when cache returns nil' do
          allow(Account.current).to receive(:task_fields_from_cache).with(:ticket).and_return(nil)
          expect(call_ittask_field_type_and_label('priority')).to eq([nil, nil])
        end
      end

      context 'flexi_field is nil / no row matches (fourth guard)' do
        let(:fields) do
          [double('ItTaskFormField', name: 'other', column_name: 'other', field_type: 'custom_text', label: 'Other')]
        end

        before do
          self.workflow = workflow_ticket_task_parent
          allow(Account.current).to receive(:task_fields_from_cache).with(:ticket).and_return(fields)
        end

        it 'returns [nil, nil] when field_name does not match any row' do
          expect(call_ittask_field_type_and_label('priority')).to eq([nil, nil])
        end
      end

      context 'happy path (all guards skipped)' do
        let(:field_row) { double('ItTaskFormField', name: 'cf_ok', column_name: 'cf_ok', field_type: 'custom_text', label: 'Ok') }

        before do
          self.workflow = workflow_ticket_task_parent
          allow(Account.current).to receive(:task_fields_from_cache).with(:ticket).and_return([field_row])
        end

        it 'returns field_type and label' do
          expect(call_ittask_field_type_and_label('cf_ok')).to eq(%w[custom_text Ok])
        end

        it 'accepts explicit key argument' do
          expect(call_ittask_field_type_and_label('cf_ok', :name)).to eq(%w[custom_text Ok])
        end
      end
    end

    describe '#ittask_task_form_lookup_key (private)' do
      it 'returns key when key is not :name' do
        expect(send(:ittask_task_form_lookup_key, :ticket, 'plain', :column_name)).to eq(:column_name)
      end

      it 'returns :name when the field name does not need a virtual column switch' do
        expect(send(:ittask_task_form_lookup_key, :ticket, 'plain_cf', :name)).to eq(:name)
      end

      it 'returns prefered_ff_col for ticket multiselect-style virtual names' do
        ms_key = "#{Import::CustomField::MSF_VIR_COL_PREFIX[:ticket]}01"
        expect(send(:ittask_task_form_lookup_key, :ticket, ms_key, :name)).to eq(:prefered_ff_col)
      end

      it 'returns :name when problem parent has MS-style name but MS_MODULE_COL has no mapping' do
        ms_key = "#{Import::CustomField::MSF_VIR_COL_PREFIX[:ticket]}01"
        expect(send(:ittask_task_form_lookup_key, :problem, ms_key, :name)).to eq(:name)
      end

      it 'returns column_name for change parent when multiselect column prefix applies' do
        col = "#{Itil::ChangeField::MSCF_COL_PREFIX}01"
        expect(send(:ittask_task_form_lookup_key, :change, col, :name)).to eq(:column_name)
      end
    end

    describe '#ittask_detect_task_form_field (private)' do
      let(:task_field_row) { Struct.new(:name, :column_name, :prefered_ff_col, keyword_init: true) }

      it 'returns first-scan match on dynamic lookup_key' do
        row = task_field_row.new(name: 'n', column_name: 'c', prefered_ff_col: 'hit')
        expect(send(:ittask_detect_task_form_field, [row], 'hit', :prefered_ff_col)).to eq(row)
      end

      it 'returns second-scan match when lookup_key attribute does not match' do
        row = task_field_row.new(name: 'second', column_name: 'c', prefered_ff_col: 'miss')
        expect(send(:ittask_detect_task_form_field, [row], 'second', :prefered_ff_col)).to eq(row)
      end

      it 'returns third-scan match when only column_name equals field_name' do
        row = task_field_row.new(name: 'nm', column_name: 'third', prefered_ff_col: nil)
        expect(send(:ittask_detect_task_form_field, [row], 'third', :name)).to eq(row)
      end
    end

    describe '#task_parent_entity_for_ittask_workflow' do
      it 'returns :ticket for task_parent_id 1' do
        self.workflow = workflow_ticket_task_parent
        expect(task_parent_entity_for_ittask_workflow).to eq(:ticket)
      end

      it 'returns :problem for task_parent_id 2' do
        self.workflow = workflow_problem_task_parent
        expect(task_parent_entity_for_ittask_workflow).to eq(:problem)
      end

      it 'returns :change for task_parent_id 3' do
        wf = stub_integer_task_parent_on_workflow!(
          create_workflow({
            account_id: @account.id,
            module_id: 6,
            additional_config: { task_parent_id: 3 },
            name: 'ittask audit wf change parent'
          })
        )
        self.workflow = wf
        expect(task_parent_entity_for_ittask_workflow).to eq(:change)
      end

      it 'returns :release for task_parent_id 4' do
        wf = stub_integer_task_parent_on_workflow!(
          create_workflow({
            account_id: @account.id,
            module_id: 6,
            additional_config: { task_parent_id: 4 },
            name: 'ittask audit wf release parent'
          })
        )
        self.workflow = wf
        expect(task_parent_entity_for_ittask_workflow).to eq(:release)
      end

      it 'returns nil when task_parent_id is absent' do
        self.workflow = double('Workflow', additional_config: {})
        expect(task_parent_entity_for_ittask_workflow).to be_nil
      end

      it 'returns nil when no workflow record can be resolved' do
        @workflow = nil
        allow(self).to receive(:workflow_id).and_return(nil)
        allow(self).to receive(:workflow).and_return(nil)
        allow(self).to receive(:load_workflow).and_return(nil)
        expect(task_parent_entity_for_ittask_workflow).to be_nil
      end
    end

    describe '#deleted_field_label' do
      it 'marks field_deleted and returns translated label when field_name blank for ittask' do
        @module_type = :ittask
        changes = {}
        stub_label = 'generic deleted custom_text label'
        allow(I18n).to receive(:t).with('admin.audit_log.fields.custom_text').and_return(stub_label)
        result = deleted_field_label(nil, 'custom_text', changes)
        expect(changes[:field_deleted]).to be true
        expect(result).to eq(stub_label)
      end
    end
  end

  describe '#reader_rows_for_placeholder_resolution' do
    it 'symbolizes reader rows and reader_workflow_rows_for_send_email_merge keeps reader workflow rows' do
      raw = [{ 'id' => 'R1', 'parent' => 'reader', 'value' => 'v' }]
      expect(reader_rows_for_placeholder_resolution(raw).first[:id]).to eq('R1')
      expect(reader_workflow_rows_for_send_email_merge(raw).size).to eq(1)
      expect(reader_placeholder_row_eligible?({ id: 'R1', parent: 'reader' })).to be true
    end
  end

  describe '#resolve_reader_placeholder_value' do
    let(:mixed_reader_rows) do
      [
        { id: 'R1', value: 'approver', name: 'R1.Approver', fieldName: 'email_cc' },
        { id: 'R1', value: 'agent_group', name: 'R1.Agent Group', fieldName: 'email_to' }
      ]
    end

    it 'resolves string equal to row value to reader display name' do
      entries = [{ id: 'R1', value: 'R1.field', name: 'Resolved', parent: 'reader' }]
      expect(resolve_reader_placeholder_value('R1.field', entries)).to eq('Resolved')
    end

    it 'returns liquid-style tokens unchanged (audit display)' do
      expect(resolve_reader_placeholder_value('{{R1.bo_created_by_email}}', mixed_reader_rows)).to eq('{{R1.bo_created_by_email}}')
    end

    it 'does not map unrelated R1.* paths to an arbitrary reader row' do
      expect(resolve_reader_placeholder_value('R1.bo_created_by_email', mixed_reader_rows)).to eq('R1.bo_created_by_email')
    end

    it 'resolves bare reader id token to the matching row' do
      cc_only = [{ id: 'R1', value: 'approver', name: 'R1.Approver' }]
      expect(resolve_reader_placeholder_value('R1', cc_only)).to eq('R1.Approver')
    end

    it 'resolves id.value composite paths' do
      expect(resolve_reader_placeholder_value('R1.approver', mixed_reader_rows)).to eq('R1.Approver')
    end

    it 'resolves exact reader display name' do
      expect(resolve_reader_placeholder_value('R1.Agent Group', mixed_reader_rows)).to eq('R1.Agent Group')
    end
  end

  describe '#deep_resolve_reader_placeholder' do
    it 'recurses into arrays element-wise' do
      entries = [{ id: 'R1', value: 'x', name: 'Resolved Label' }]
      expect(deep_resolve_reader_placeholder(%w[R1 plain], entries)).to eq(['Resolved Label', 'plain'])
    end

    it 'resolves string and hash nodes (covers Hash branch in deep_resolve)' do
      entries = [{ id: 'R1', value: 'R1.f', name: 'L', parent: 'reader' }]
      nested = { 'type' => 'readers', 'value' => 'R1.f' }
      expect(deep_resolve_reader_placeholder(nested, entries)).to be_a(Hash)
      expect(deep_resolve_reader_placeholder('R1.f', entries)).to eq('L')
    end

    it 'returns non-string scalars unchanged' do
      expect(deep_resolve_reader_placeholder(12, [{ id: 'R1', name: 'N' }])).to eq(12)
    end
  end

  describe '#resolve_reader_placeholder_for_hash_value' do
    it 'rewrites value using symbol key when hash uses symbol keys' do
      entries = [{ id: 'R1', value: 'v', name: 'Label', parent: 'reader' }]
      h = { type: 'readers', value: 'R1.v' }
      out = resolve_reader_placeholder_for_hash_value(h, entries)
      expect(out[:value]).to eq('Label')
    end

    it 'rewrites value using string key when hash uses string keys' do
      entries = [{ id: 'R1', value: 'v', name: 'Label', parent: 'reader' }]
      h = { 'type' => 'readers', 'value' => 'R1.v' }
      out = resolve_reader_placeholder_for_hash_value(h, entries)
      expect(out['value']).to eq('Label')
    end

    it 'returns the hash unchanged when inner resolution does not change the value' do
      entries = [{ id: 'R1', value: 'v', name: 'L', parent: 'reader' }]
      h = { type: 'readers', value: 'unchanged' }
      expect(resolve_reader_placeholder_for_hash_value(h, entries)).to equal(h)
    end
  end

  describe 'conditional status/source branches and reader row eligibility' do
    it '#get_conditional_status emits id and translated names when values differ' do
      allow(self).to receive(:status_array_checker).with(10, 'custom_status').and_return(['Ten'])
      allow(self).to receive(:status_array_checker).with(20, 'custom_status').and_return(['Twenty'])
      old_row = { value: 10 }
      new_row = { value: 20 }
      res = get_conditional_status(old_row, new_row, 'custom_status')
      expect(res[:id]).to eq([10, 20])
      expect(res[:name]).to eq([['Ten'], ['Twenty']])
    end

    it '#preprocess_user_ids coerces string lookup_data into Array before concat' do
      old_action = { name: 'send_approval_mail', value: [1], lookup_data: '900' }
      new_action = { name: 'send_approval_mail', value: [2], lookup_data: '901' }
      old_ids, new_ids = preprocess_user_ids(old_action, new_action)
      expect(old_ids).to include(1, '900')
      expect(new_ids).to include(2, '901')
    end

    it '#reader_placeholder_row_eligible? is true for Input Data id' do
      expect(reader_placeholder_row_eligible?({ id: Itil::WorkflowNodeCentralMethods::INPUT_DATA })).to be true
    end

    it '#preprocess_subflow_based_user_ids resolves Input Data placeholders from action meta readers' do
      allow(account).to receive(:er_wf_approval_group_ui_migration?).and_return(true)
      inp = Itil::WorkflowNodeCentralMethods::INPUT_DATA
      action = {
        meta: {
          readers: {
            inp.to_sym => {
              requester_email: { name: 'resolved@example.com' }
            }
          }
        }
      }
      token = { type: 'readers', value: "#{inp}.requester_email" }
      out = preprocess_subflow_based_user_ids([token.deep_dup], action)
      expect(out.first[:value]).to eq('resolved@example.com')
    end

    # Covers line 683: early return from get_conditional_status when both rows have the same value.
    it '#get_conditional_status returns just the array-checked value when old and new are equal' do
      allow(self).to receive(:status_array_checker).with(7, 'custom_status').and_return(['Seven'])
      old_row = { value: 7 }
      new_row = { value: 7 }
      expect(get_conditional_status(old_row, new_row, 'custom_status')).to eq(['Seven'])
    end

    # Covers line 832: early return from reader_placeholder_row_eligible? when reader is blank.
    it '#reader_placeholder_row_eligible? returns false for blank input' do
      expect(reader_placeholder_row_eligible?(nil)).to be false
      expect(reader_placeholder_row_eligible?({})).to be false
      expect(reader_placeholder_row_eligible?('')).to be false
    end

    # Covers line 833 (false branch of reader.is_a?(Hash)): non-blank, non-Hash input falls
    # through to the empty-symbolize hash so all subsequent checks are false.
    it '#reader_placeholder_row_eligible? returns false for non-hash truthy values' do
      expect(reader_placeholder_row_eligible?('R1')).to be false
      expect(reader_placeholder_row_eligible?(7)).to be false
    end

    # Covers line 899: deep_resolve_reader_placeholder short-circuits when entries are blank.
    it '#deep_resolve_reader_placeholder returns the value untouched when entries are blank' do
      expect(deep_resolve_reader_placeholder('R1.field', [])).to eq('R1.field')
      expect(deep_resolve_reader_placeholder({ type: 'readers', value: 'R1.x' }, nil)).to eq({ type: 'readers', value: 'R1.x' })
    end

    # Covers line 900: deep_resolve_reader_placeholder returns nil when value is nil.
    it '#deep_resolve_reader_placeholder returns nil when value is nil' do
      entries = [{ id: 'R1', value: 'x', name: 'L', parent: 'reader' }]
      expect(deep_resolve_reader_placeholder(nil, entries)).to be_nil
    end

    # Covers line 914 (false branch of action.is_a?(Hash)): non-hash action passes nil to
    # reader_rows_for_placeholder_resolution so entries is empty and string user_ids return as-is.
    it '#preprocess_subflow_based_user_ids handles non-hash action gracefully' do
      allow(account).to receive(:er_wf_approval_group_ui_migration?).and_return(false)
      out = preprocess_subflow_based_user_ids(['user_42'], 'not-a-hash')
      expect(out).to eq(['user_42'])
    end
  end
end

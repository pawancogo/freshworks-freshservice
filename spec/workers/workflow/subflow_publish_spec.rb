# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Workflow::SubflowPublish, type: :unit do
  include TicketHelper
  include Itil::AdminHelper
  include WorkflowsHelper
  include WorkspaceHelper
  include ControllerTestHelper

  setup :activate_authlogic

  let(:worker) { described_class.new }
  let(:user) { add_test_agent(@account).make_current }
  let(:current_user_id) { user.id }
  let(:workspace_id) { Workspace.current.display_id }
  let(:module_scope_name) { 'ticket_workflows' }
  let(:controller_name) { 'workflows' }
  let(:args) do
    {
      subflow_id: subflow.id,
      current_user_id: current_user_id,
      workspace_id: workspace_id
    }
  end

  let(:subflow) { create_workflow({ account_id: @account.id, module_id: 1, workflow_type: Workflow::TYPES[:subflow], parent_id: parent_workflow.id }) }
  let(:parent_workflow) { create_workflow({ account_id: @account.id, module_id: 1, status: Workflow::STATES[:active] }) }
  let(:referenced_workflow) { create_workflow({ account_id: @account.id, module_id: 1, status: Workflow::STATES[:active] }) }

  before_all do
    ActsAsTenant.current_tenant = @account
    @account.features.workflow.create
    @account.workspaces.first.make_current
    @user = add_test_agent(@account).make_current
  end

  before(:each) do
    log_in(@agent)
    allow(ActsAsTenant).to receive(:current_tenant).and_return(@account)
    allow(Account).to receive(:current).and_return(@account)
    allow(Workspace).to receive(:current).and_return(@account.workspaces.first)
    allow(User).to receive(:current).and_return(user)

    # Mock helper methods
    allow(worker).to receive(:get_referenced_workflow_ids).and_return([referenced_workflow.id])
    allow(worker).to receive(:create_cloned_workflow)
    allow(worker).to receive(:remove_non_editable_workflow_in_redis)
    allow(NewRelic::Agent).to receive(:notice_error)
  end

  it { is_expected.to be_retryable 0 }
  it { is_expected.to be_processed_in :subflow_publish }

  describe '#perform' do
    context 'when successful' do
      before do
        allow(worker).to receive(:update_dependencies)
        allow(worker).to receive(:send_publish_email)
      end

      it 'processes the subflow publish successfully' do
        expect(worker).to receive(:set_current_scope_values).with(args)
        expect(worker).to receive(:update_dependencies)
        expect(worker).to receive(:send_publish_email)
        expect(worker).to receive(:remove_non_editable_workflow_in_redis).with(subflow.id)

        worker.perform(args)
      end

      it 'finds the subflow by id' do
        expect(@account.workflows).to receive(:find).with(subflow.id).and_return(subflow)
        worker.perform(args)
      end

      it 'initializes failed and succeeded workflows arrays' do
        worker.perform(args)
        expect(worker.instance_variable_get(:@failed_workflows)).to eq([])
        expect(worker.instance_variable_get(:@succeeded_workflows)).to eq([])
      end
    end

    context 'when subflow is not found' do
      before do
        allow(@account.workflows).to receive(:find).with(subflow.id).and_raise(ActiveRecord::RecordNotFound)
      end

      it 'raises an error' do
        expect { worker.perform(args) }.to raise_error(ActiveRecord::RecordNotFound)
      end
    end
  end

  describe '#set_current_scope_values' do
    it 'sets current user, workspace, tenant, and other scope values' do
      expect(worker).to receive(:set_current_user).with(args)
      expect(worker).to receive(:set_current_ws).with(args)
      expect(ActsAsTenant).to receive(:current_tenant=).with(Account.current)

      worker.send(:set_current_scope_values, args)
    end
  end

  describe '#controller_name' do
    before do
      worker.instance_variable_set(:@subflow, subflow)
    end

    context 'when module_id is 1' do
      before do
        allow(subflow).to receive(:module_id).and_return(1)
      end

      it 'returns ticket_automators' do
        expect(worker.send(:controller_name)).to eq('ticket_automators')
      end
    end

    context 'when module_id is 2' do
      before do
        allow(subflow).to receive(:module_id).and_return(2)
      end

      it 'returns problem_automators' do
        expect(worker.send(:controller_name)).to eq('problem_automators')
      end
    end

    context 'when module_id is 3' do
      before do
        allow(subflow).to receive(:module_id).and_return(3)
      end

      it 'returns change_automators' do
        expect(worker.send(:controller_name)).to eq('change_automators')
      end
    end

    context 'when module_id is 4' do
      before do
        allow(subflow).to receive(:module_id).and_return(4)
      end

      it 'returns release_automators' do
        expect(worker.send(:controller_name)).to eq('release_automators')
      end
    end

    context 'when module_id is 5' do
      before do
        allow(subflow).to receive(:module_id).and_return(5)
      end

      it 'returns asset_automators' do
        expect(worker.send(:controller_name)).to eq('asset_automators')
      end
    end

    context 'when module_id is 6' do
      before do
        allow(subflow).to receive(:module_id).and_return(6)
      end

      it 'returns task_automators' do
        expect(worker.send(:controller_name)).to eq('task_automators')
      end
    end

    context 'when module_id is 7' do
      before do
        allow(subflow).to receive(:module_id).and_return(7)
      end

      it 'returns alert_automators' do
        expect(worker.send(:controller_name)).to eq('alert_automators')
      end
    end

    context 'when module_id is 8' do
      before do
        allow(subflow).to receive(:module_id).and_return(8)
      end

      it 'returns application_user_automators' do
        expect(worker.send(:controller_name)).to eq('application_user_automators')
      end
    end

    context 'when module_id is unknown' do
      before do
        allow(subflow).to receive(:module_id).and_return(999)
      end

      it 'returns ticket_automators as default' do
        expect(worker.send(:controller_name)).to eq('ticket_automators')
      end
    end

    context 'when module_id is nil' do
      before do
        allow(subflow).to receive(:module_id).and_return(nil)
      end

      it 'returns ticket_automators as default' do
        expect(worker.send(:controller_name)).to eq('ticket_automators')
      end
    end

    context 'when module_id is 0' do
      before do
        allow(subflow).to receive(:module_id).and_return(0)
      end

      it 'returns ticket_automators as default' do
        expect(worker.send(:controller_name)).to eq('ticket_automators')
      end
    end

    context 'when module_id is negative' do
      before do
        allow(subflow).to receive(:module_id).and_return(-1)
      end

      it 'returns ticket_automators as default' do
        expect(worker.send(:controller_name)).to eq('ticket_automators')
      end
    end
  end

  describe '#get_workflow_hash' do
    before do
      worker.instance_variable_set(:@workflow, referenced_workflow)
      worker.instance_variable_set(:@controller_name, controller_name)
      allow(referenced_workflow).to receive(:workspace_id).and_return(workspace_id)
      allow(@account).to receive(:full_domain).and_return('test.freshservice.com')
    end

    context 'when cloned workflow is nil' do
      before do
        worker.instance_variable_set(:@cloned_workflow, nil)
      end

      it 'returns original workflow hash' do
        result = worker.send(:get_workflow_hash, true)
        expected_url = "https://test.freshservice.com/ws/#{workspace_id}/admin/#{controller_name}/#{referenced_workflow.id}"
        expect(result).to eq({ name: referenced_workflow.name, url: expected_url })
      end
    end

    context 'when publish status is false' do
      let(:cloned_workflow) { double('cloned_workflow', id: 123, name: 'Cloned Workflow', workspace_id: workspace_id) }

      before do
        worker.instance_variable_set(:@cloned_workflow, cloned_workflow)
      end

      it 'returns original workflow hash' do
        result = worker.send(:get_workflow_hash, false)
        expected_url = "https://test.freshservice.com/ws/#{workspace_id}/admin/#{controller_name}/#{referenced_workflow.id}"
        expect(result).to eq({ name: referenced_workflow.name, url: expected_url })
      end
    end

    context 'when cloned workflow exists and publish status is true' do
      let(:cloned_workflow) { double('cloned_workflow', id: 123, name: 'Cloned Workflow', workspace_id: workspace_id) }

      before do
        worker.instance_variable_set(:@cloned_workflow, cloned_workflow)
      end

      it 'returns cloned workflow hash' do
        result = worker.send(:get_workflow_hash, true)
        expected_url = "https://test.freshservice.com/ws/#{workspace_id}/admin/#{controller_name}/#{cloned_workflow.id}"
        expect(result).to eq({ name: cloned_workflow.name, url: expected_url })
      end
    end
  end

  describe '#update_dependencies' do
    let(:workflow_ids) { [referenced_workflow.id] }

    before do
      allow(worker).to receive(:get_referenced_workflow_ids).with(subflow.parent_id).and_return(workflow_ids)
      allow(@account.workflows).to receive(:find).with(referenced_workflow.id).and_return(referenced_workflow)
      allow(Workflow::ModuleFactory).to receive(:get_composite_workflow).with(referenced_workflow).and_return(double('composite_workflow', type: Workflow::Constants::EVENT_BASED_WF_TYPE))
      worker.instance_variable_set(:@subflow, subflow)
      worker.instance_variable_set(:@failed_workflows, [])
      worker.instance_variable_set(:@succeeded_workflows, [])
    end

    context 'when no referenced workflows exist' do
      before do
        allow(worker).to receive(:get_referenced_workflow_ids).with(subflow.parent_id).and_return([])
      end

      it 'does not process any workflows' do
        expect(worker).not_to receive(:safe_send)
        worker.send(:update_dependencies)
        expect(worker.instance_variable_get(:@failed_workflows)).to be_empty
        expect(worker.instance_variable_get(:@succeeded_workflows)).to be_empty
      end
    end

    context 'when workflow is not archived' do
      before do
        allow(referenced_workflow).to receive(:status).and_return(Workflow::STATES[:active])
      end

      it 'processes the workflow' do
        expect(worker).to receive(:safe_send).with(:process_active_workflow).and_return(true)
        expect(worker).to receive(:get_workflow_hash).with(true).and_return({ name: referenced_workflow.name, url: 'test_url' })
        worker.send(:update_dependencies)
        expect(worker.instance_variable_get(:@failed_workflows)).to be_empty
        expect(worker.instance_variable_get(:@succeeded_workflows)).to have(1).item
      end

      it 'retries up to 3 times on failure' do
        expect(worker).to receive(:safe_send).with(:process_active_workflow).and_return(false, false, true)
        expect(worker).to receive(:get_workflow_hash).with(true).and_return({ name: referenced_workflow.name, url: 'test_url' })
        worker.send(:update_dependencies)
        expect(worker.instance_variable_get(:@failed_workflows)).to be_empty
        expect(worker.instance_variable_get(:@succeeded_workflows)).to have(1).item
      end

      it 'adds to failed workflows after 3 failed attempts' do
        expect(worker).to receive(:safe_send).with(:process_active_workflow).and_return(false, false, false)
        expect(worker).to receive(:get_workflow_hash).with(false).and_return({ name: referenced_workflow.name, url: 'test_url' })
        worker.send(:update_dependencies)
        expect(worker.instance_variable_get(:@failed_workflows)).to have(1).item
        expect(worker.instance_variable_get(:@succeeded_workflows)).to be_empty
      end
    end

    context 'when workflow is archived' do
      before do
        allow(referenced_workflow).to receive(:status).and_return(Workflow::STATES[:archive])
      end

      it 'skips archived workflows' do
        expect(worker).not_to receive(:safe_send)
        worker.send(:update_dependencies)
        expect(worker.instance_variable_get(:@failed_workflows)).to be_empty
        expect(worker.instance_variable_get(:@succeeded_workflows)).to be_empty
      end
    end

    context 'when multiple workflows exist' do
      let(:workflow_ids) { [referenced_workflow.id, referenced_workflow.id + 1] }
      let(:second_workflow) { create_workflow({ account_id: @account.id, module_id: 1 }) }

      before do
        allow(@account.workflows).to receive(:find).with(referenced_workflow.id + 1).and_return(second_workflow)
        allow(Workflow::ModuleFactory).to receive(:get_composite_workflow).with(second_workflow).and_return(double('composite_workflow', type: Workflow::Constants::EVENT_BASED_WF_TYPE))
      end

      it 'processes all workflows' do
        referenced_workflow.status = 1
        referenced_workflow.save!
        expect(worker).to receive(:safe_send).with(:process_active_workflow).and_return(true)
        expect(worker).to receive(:safe_send).with(:process_draft_workflow).and_return(true)
        expect(worker).to receive(:get_workflow_hash).twice.and_return({ name: 'test', url: 'test_url' })
        worker.send(:update_dependencies)
        expect(worker.instance_variable_get(:@succeeded_workflows)).to have(2).items
      end
    end
  end

  describe '#process_active_workflow' do
    before do
      worker.instance_variable_set(:@workflow, referenced_workflow)
    end

    context 'when processing succeeds' do
      it 'calls process_workflow and returns true' do
        expect(worker).to receive(:process_workflow)
        allow(Rails.logger).to receive(:info) # Allow any info logging

        result = worker.send(:process_active_workflow)
        expect(result).to be true
      end

      it 'sets activated_by and activated_at on cloned workflow when status is active' do
        allow(worker).to receive(:create_cloned_workflow).and_call_original
        allow(worker).to receive(:remove_non_editable_workflow_in_redis)
        allow(Rails.logger).to receive(:info)

        worker.instance_variable_set(:@subflow, subflow)
        referenced_workflow.update(status: Workflow::STATES[:active])

        result = worker.send(:process_active_workflow)

        cloned_workflow = worker.instance_variable_get(:@cloned_workflow)

        expect(result).to be true
        expect(cloned_workflow).to be_present
        expect(cloned_workflow.status).to eq(Workflow::STATES[:active])
        expect(cloned_workflow.activated_by).to eq(user.id)
        expect(cloned_workflow.activated_at).to be_present
        expect(cloned_workflow.activated_at).to be_within(2.seconds).of(Time.zone.now)
        expect(cloned_workflow.deactivated_by).to be_nil
        expect(cloned_workflow.deactivated_at).to be_nil
      end
    end

    context 'when processing fails with exception' do
      let(:exception) { StandardError.new('Test error') }

      it 'logs error and returns false' do
        allow(Rails.logger).to receive(:info) # Allow any info logging
        expect(worker).to receive(:process_workflow).and_raise(exception)
        expect(worker).to receive(:log_errors).with(exception)

        result = worker.send(:process_active_workflow)
        expect(result).to be false
      end
    end
  end

  describe '#process_inactive_workflow' do
    before do
      worker.instance_variable_set(:@workflow, referenced_workflow)
    end

    context 'when processing succeeds' do
      it 'calls process_workflow and returns true' do
        expect(worker).to receive(:process_workflow)
        allow(Rails.logger).to receive(:info) # Allow any info logging

        result = worker.send(:process_inactive_workflow)
        expect(result).to be true
      end

      it 'sets deactivated_by and deactivated_at on cloned workflow when status is inactive' do
        allow(worker).to receive(:create_cloned_workflow).and_call_original
        allow(worker).to receive(:remove_non_editable_workflow_in_redis)
        allow(Rails.logger).to receive(:info)

        worker.instance_variable_set(:@subflow, subflow)
        referenced_workflow.update(status: Workflow::STATES[:inactive])

        result = worker.send(:process_inactive_workflow)

        cloned_workflow = worker.instance_variable_get(:@cloned_workflow)

        expect(result).to be true
        expect(cloned_workflow).to be_present
        expect(cloned_workflow.status).to eq(Workflow::STATES[:inactive])
        expect(cloned_workflow.deactivated_by).to eq(user.id)
        expect(cloned_workflow.deactivated_at).to be_present
        expect(cloned_workflow.deactivated_at).to be_within(2.seconds).of(Time.zone.now)
        expect(cloned_workflow.activated_by).to be_nil
        expect(cloned_workflow.activated_at).to be_nil
      end
    end

    context 'when processing fails with exception' do
      let(:exception) { StandardError.new('Test error') }

      it 'logs error and returns false' do
        allow(Rails.logger).to receive(:info) # Allow any info logging
        expect(worker).to receive(:process_workflow).and_raise(exception)
        expect(worker).to receive(:log_errors).with(exception)

        result = worker.send(:process_inactive_workflow)
        expect(result).to be false
      end
    end
  end

  describe '#process_draft_workflow' do
    let(:node) { double('node', node_mapping: double('node_mapping', subflow_id: subflow.parent_id)) }
    let(:nodes_relation) { double('nodes_relation') }

    before do
      worker.instance_variable_set(:@workflow, referenced_workflow)
      worker.instance_variable_set(:@subflow, subflow)
      allow(referenced_workflow).to receive(:nodes).and_return(nodes_relation)
      allow(nodes_relation).to receive(:where).and_return([node])
    end

    context 'when processing succeeds' do
      it 'updates subflow node mappings and returns true' do
        allow(Rails.logger).to receive(:info) # Allow any info logging
        stub_const('Workflow::WORKFLOW_CONSTANTS', { subflow: (90001..95000), loop_block: (85001..90000) })
        expect(nodes_relation).to receive(:where).with(wf_node: Workflow::WORKFLOW_CONSTANTS[:subflow]).and_return([node])
        expect(node.node_mapping).to receive(:subflow_id=).with(subflow.id)
        expect(node.node_mapping).to receive(:save)

        result = worker.send(:process_draft_workflow)
        expect(result).to be true
      end
    end

    context 'when node mapping subflow_id does not match' do
      before do
        allow(node.node_mapping).to receive(:subflow_id).and_return(999)
      end

      it 'does not update the node mapping' do
        expect(node.node_mapping).not_to receive(:subflow_id=)
        expect(node.node_mapping).not_to receive(:save)

        result = worker.send(:process_draft_workflow)
        expect(result).to be false
      end
    end

    context 'when processing fails with exception' do
      let(:exception) { StandardError.new('Test error') }

      it 'logs error and returns false' do
        allow(Rails.logger).to receive(:info) # Allow any info logging
        stub_const('Workflow::WORKFLOW_CONSTANTS', { subflow: (90001..95000), loop_block: (85001..90000) })
        expect(nodes_relation).to receive(:where).with(wf_node: Workflow::WORKFLOW_CONSTANTS[:subflow]).and_raise(exception)
        expect(worker).to receive(:log_errors).with(exception)

        result = worker.send(:process_draft_workflow)
        expect(result).to be false
      end
    end
  end

  describe '#process_workflow' do
    let(:cloned_workflow) { double('cloned_workflow') }
    let(:child_workflow) { double('child_workflow') }

    before do
      worker.instance_variable_set(:@workflow, referenced_workflow)
      worker.instance_variable_set(:@subflow, subflow)

      allow(worker).to receive(:clone_workflow_data).and_return(cloned_workflow)
      allow(worker).to receive(:publish_workflow)
      allow(worker).to receive(:update_child_workflow)
      allow(worker).to receive(:update_cloned_workflow)
      allow(referenced_workflow).to receive(:update!)
      allow(@account.workflows).to receive(:build).and_return(cloned_workflow)
      allow(cloned_workflow).to receive(:module_id=)
      allow(cloned_workflow).to receive(:workspace_id=)
      allow(cloned_workflow).to receive(:save!)
      allow(cloned_workflow).to receive(:instance_variable_set)
    end

    it 'executes the complete workflow processing in transaction' do
      current_time = Time.now.utc
      allow(Time).to receive(:now).and_return(current_time)

      expect(referenced_workflow).to receive(:instance_variable_set).with(:@dont_audit_draft, true)
      expect(worker).to receive(:clone_workflow_data).with(@account.workflows, referenced_workflow, subflow.id, subflow.parent_id, false).and_return(cloned_workflow)
      expect(worker).to receive(:publish_workflow)
      expect(worker).to receive(:save_data)

      worker.send(:process_workflow)
    end

    it 'sets @dont_audit_draft instance variable to prevent audit events' do
      expect(referenced_workflow).to receive(:instance_variable_set).with(:@dont_audit_draft, true)
      expect(worker).to receive(:clone_workflow_data).with(@account.workflows, referenced_workflow, subflow.id, subflow.parent_id, false).and_return(cloned_workflow)
      expect(worker).to receive(:publish_workflow)
      expect(worker).to receive(:save_data)

      worker.send(:process_workflow)
    end

    it 'sets @exclude_draft flag on cloned workflow to skip draft logic' do
      expect(cloned_workflow).to receive(:instance_variable_set).with(:@exclude_draft, true)
      allow(cloned_workflow).to receive(:instance_variable_set).with(:@update_loop_properties, true)

      worker.send(:process_workflow)
    end

    it 'sets @update_loop_properties flag on cloned workflow to enable loop property updates' do
      allow(cloned_workflow).to receive(:instance_variable_set).with(:@exclude_draft, true)
      expect(cloned_workflow).to receive(:instance_variable_set).with(:@update_loop_properties, true)

      worker.send(:process_workflow)
    end

    it 'configures cloned workflow with both control flags for proper workflow cloning behavior' do
      expect(cloned_workflow).to receive(:instance_variable_set).with(:@exclude_draft, true).ordered
      expect(cloned_workflow).to receive(:instance_variable_set).with(:@update_loop_properties, true).ordered

      worker.send(:process_workflow)
    end
  end

  describe '#publish_workflow' do
    let(:cloned_workflow) { double('cloned_workflow', id: 1) }

    before do
      worker.instance_variable_set(:@workflow, referenced_workflow)
      worker.instance_variable_set(:@cloned_workflow, cloned_workflow)

      allow(cloned_workflow).to receive(:api_name=)
      allow(cloned_workflow).to receive(:status=)
      allow(cloned_workflow).to receive(:position=)
      allow(cloned_workflow).to receive(:account_id=)
      allow(cloned_workflow).to receive(:deleted=)
      allow(referenced_workflow).to receive(:api_name).and_return('test_api_name')
      allow(referenced_workflow).to receive(:position).and_return(1)
      allow(referenced_workflow).to receive(:deleted).and_return(false)
    end

    it 'logs publishing message' do
      allow(Rails.logger).to receive(:info) # Allow any info logging
      worker.send(:publish_workflow)
    end

    context 'when original workflow is active' do
      before do
        allow(referenced_workflow).to receive(:status).and_return(Workflow::STATES[:active])
      end

      it 'sets cloned workflow status to active' do
        expect(cloned_workflow).to receive(:api_name=).with('test_api_name')
        expect(cloned_workflow).to receive(:status=).with(Workflow::STATES[:active])
        expect(cloned_workflow).to receive(:position=).with(1)
        expect(cloned_workflow).to receive(:account_id=).with(@account.id)

        worker.send(:publish_workflow)
      end
    end

    context 'when original workflow is inactive' do
      before do
        allow(referenced_workflow).to receive(:status).and_return(Workflow::STATES[:inactive])
      end

      it 'sets cloned workflow status to inactive' do
        expect(cloned_workflow).to receive(:status=).with(Workflow::STATES[:inactive])
        worker.send(:publish_workflow)
      end
    end

    context 'when original workflow is draft' do
      before do
        allow(referenced_workflow).to receive(:status).and_return(Workflow::STATES[:draft])
      end

      it 'sets cloned workflow status to inactive' do
        expect(cloned_workflow).to receive(:status=).with(Workflow::STATES[:inactive])
        worker.send(:publish_workflow)
      end
    end

    context 'when original workflow has deleted flag set' do
      before do
        allow(referenced_workflow).to receive(:deleted).and_return(true)
        allow(referenced_workflow).to receive(:status).and_return(Workflow::STATES[:active])
      end

      it 'copies deleted flag to cloned workflow' do
        expect(cloned_workflow).to receive(:deleted=).with(true)
        worker.send(:publish_workflow)
      end
    end

    context 'when original workflow is not deleted' do
      before do
        allow(referenced_workflow).to receive(:deleted).and_return(false)
        allow(referenced_workflow).to receive(:status).and_return(Workflow::STATES[:active])
      end

      it 'sets deleted flag to false on cloned workflow' do
        expect(cloned_workflow).to receive(:deleted=).with(false)
        worker.send(:publish_workflow)
      end
    end
  end

  describe '#update_child_workflow' do
    let(:cloned_workflow) { double('cloned_workflow', id: 123) }
    let(:child_workflow) { double('child_workflow') }

    before do
      worker.instance_variable_set(:@workflow, referenced_workflow)
      worker.instance_variable_set(:@cloned_workflow, cloned_workflow)
    end

    context 'when child workflow exists' do
      before do
        allow(referenced_workflow).to receive(:child_workflow).and_return(child_workflow)
      end

      it 'updates child workflow parent_id' do
        allow(Rails.logger).to receive(:info) # Allow any info logging
        expect(child_workflow).to receive(:parent_id=).with(cloned_workflow.id)
        expect(child_workflow).to receive(:save!)

        worker.send(:update_child_workflow)
      end
    end

    context 'when child workflow does not exist' do
      before do
        allow(referenced_workflow).to receive(:child_workflow).and_return(nil)
      end

      it 'does not update anything' do
        allow(Rails.logger).to receive(:info) # Allow any info logging
        expect { worker.send(:update_child_workflow) }.not_to raise_error
      end
    end
  end

  describe '#update_cloned_workflow' do
    let(:cloned_workflow) { double('cloned_workflow') }

    before do
      worker.instance_variable_set(:@workflow, referenced_workflow)
      worker.instance_variable_set(:@cloned_workflow, cloned_workflow)
    end

    it 'sets parent_id and saves cloned workflow' do
      expect(cloned_workflow).to receive(:parent_id=).with(referenced_workflow.id)
      expect(cloned_workflow).to receive(:save!)

      worker.send(:update_cloned_workflow)
    end
  end

  describe '#log_errors' do
    let(:exception) { StandardError.new('Test error message') }
    let(:backtrace) { %w[line1 line2 line3 line4 line5 line6 line7 line8 line9 line10 line11] }

    before do
      worker.instance_variable_set(:@workflow, referenced_workflow)
      allow(exception).to receive(:backtrace).and_return(backtrace)
    end

    it 'logs error details and notifies NewRelic' do
      expected_error_msg = "#{exception}\nMessage - #{exception.message}\nBacktrace -\n#{backtrace[0...10].join("\n")}"

      expect(NewRelic::Agent).to receive(:notice_error).with(exception, {
        description: "Error while process subflow publish for workflow #{referenced_workflow}\nError Message - #{expected_error_msg}"
      })
      expect(Rails.logger).to receive(:info).with("Workflow publish for subflow exception: #{referenced_workflow.id}} message: #{exception.message}")

      worker.send(:log_errors, exception)
    end
  end

  describe '#send_publish_email' do
    before do
      worker.instance_variable_set(:@subflow, subflow)
      worker.instance_variable_set(:@succeeded_workflows, [{ name: 'Test Workflow', url: 'test_url' }])
      worker.instance_variable_set(:@failed_workflows, [])
      allow(UserNotifier).to receive(:send_with_sidekiq)
    end

    it 'sends publish notification email' do
      expect(UserNotifier).to receive(:send_with_sidekiq).with(:subflow_publish_notifier, @account, {
        to_email: user.email,
        language: user.language,
        subflow_name: subflow.name,
        published_workflows: [{ name: 'Test Workflow', url: 'test_url' }],
        failed_workflows: []
      })

      worker.send(:send_publish_email)
    end

    context 'when User.current is nil' do
      before do
        allow(User).to receive(:current).and_return(nil)
      end

      it 'raises an error' do
        expect { worker.send(:send_publish_email) }.to raise_error(NoMethodError)
      end
    end
  end
end

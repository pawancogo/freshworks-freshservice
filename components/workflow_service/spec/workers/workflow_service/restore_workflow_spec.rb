# frozen_string_literal: true
require 'spec_helper'

RSpec.describe WorkflowService::RestoreWorkflow, type: :unit do
  include WorkflowsHelper

  let(:worker) { described_class.new }
  let(:account) { Account.current }
  let(:workspace) { Workspace.current }
  let(:user) { User.current }
  let(:client_ip) { '192.168.1.1' }

  describe '#restore_deleted_workflows' do
    let(:workflow_ids) { [1, 2, 3] }
    let(:deleted_workflow1) { double('workflow1', id: 1, account_id: 123, subflow?: false, inactive?: false) }
    let(:deleted_workflow2) { double('workflow2', id: 2, account_id: 123, subflow?: true, inactive?: true) }
    let(:deleted_workflow3) { double('workflow3', id: 3, account_id: 123, subflow?: true, inactive?: false) }
    let(:deleted_workflows_relation) { double('deleted_workflows_relation') }
    let(:ws_all_workflows_relation) { double('ws_all_workflows_relation') }

    before do
      allow(Workspace.current).to receive(:ws_all_workflows).and_return(ws_all_workflows_relation)
      allow(ws_all_workflows_relation).to receive(:deleted_workflows).and_return(deleted_workflows_relation)

      # Set up flexible mocking for different test scenarios
      allow(deleted_workflows_relation).to receive(:where).with(id: [1]).and_return([deleted_workflow1])
      allow(deleted_workflows_relation).to receive(:where).with(id: [2]).and_return([deleted_workflow2])
      allow(deleted_workflows_relation).to receive(:where).with(id: [3]).and_return([deleted_workflow3])
      allow(deleted_workflows_relation).to receive(:where).with(id: workflow_ids).and_return([deleted_workflow1, deleted_workflow2, deleted_workflow3])
      allow(deleted_workflows_relation).to receive(:where).with(id: []).and_return([])
    end

    context 'when restoring regular workflows' do
      it 'restores workflows by setting deleted to false' do
        expect(deleted_workflow1).to receive(:safe_send).with(:set_api_name)
        expect(deleted_workflow1).to receive(:update).with({ deleted: false }).and_return(true)

        worker.send(:restore_deleted_workflows, [1])
      end

      it 'calls safe_send with set_api_name for each workflow' do
        [deleted_workflow1, deleted_workflow2, deleted_workflow3].each do |workflow|
          expect(workflow).to receive(:safe_send).with(:set_api_name)
          allow(workflow).to receive(:update).and_return(true)
        end

        worker.send(:restore_deleted_workflows, workflow_ids)
      end
    end

    context 'when restoring subflow workflows' do
      context 'and the subflow is inactive' do
        it 'sets status to draft and deleted to false' do
          expect(deleted_workflow2).to receive(:safe_send).with(:set_api_name)
          expect(deleted_workflow2).to receive(:update).with({
            deleted: false,
            status: Workflow::STATES[:draft]
          }).and_return(true)

          worker.send(:restore_deleted_workflows, [2])
        end
      end

      context 'and the subflow is not inactive' do
        it 'only sets deleted to false' do
          expect(deleted_workflow3).to receive(:safe_send).with(:set_api_name)
          expect(deleted_workflow3).to receive(:update).with({ deleted: false }).and_return(true)

          worker.send(:restore_deleted_workflows, [3])
        end
      end
    end

    context 'when workflow update fails' do
      before do
        allow(deleted_workflow1).to receive(:safe_send).with(:set_api_name)
        allow(deleted_workflow1).to receive(:update).and_return(false)
      end

      it 'logs an error message' do
        expect(Rails.logger).to receive(:info).with(
          'workflow restoration failed - 123 - 1'
        )

        worker.send(:restore_deleted_workflows, [1])
      end
    end

    context 'when workflow update succeeds' do
      before do
        allow(deleted_workflow1).to receive(:safe_send).with(:set_api_name)
        allow(deleted_workflow1).to receive(:update).and_return(true)
      end

      it 'does not log any error message' do
        expect(Rails.logger).not_to receive(:info)

        worker.send(:restore_deleted_workflows, [1])
      end
    end

    context 'with empty workflow ids' do
      it 'does not attempt to restore any workflows' do
        expect(deleted_workflows_relation).to receive(:where).with(id: []).and_return([])

        worker.send(:restore_deleted_workflows, [])
      end
    end

    context 'with mixed workflow types' do
      it 'handles each workflow according to its type and state' do
        # Regular workflow
        expect(deleted_workflow1).to receive(:safe_send).with(:set_api_name)
        expect(deleted_workflow1).to receive(:update).with({ deleted: false }).and_return(true)

        # Inactive subflow
        expect(deleted_workflow2).to receive(:safe_send).with(:set_api_name)
        expect(deleted_workflow2).to receive(:update).with({
          deleted: false,
          status: Workflow::STATES[:draft]
        }).and_return(true)

        # Active subflow
        expect(deleted_workflow3).to receive(:safe_send).with(:set_api_name)
        expect(deleted_workflow3).to receive(:update).with({ deleted: false }).and_return(true)

        worker.send(:restore_deleted_workflows, workflow_ids)
      end
    end

    context 'when some workflows fail and some succeed' do
      before do
        # First workflow succeeds
        allow(deleted_workflow1).to receive(:safe_send).with(:set_api_name)
        allow(deleted_workflow1).to receive(:update).and_return(true)

        # Second workflow fails
        allow(deleted_workflow2).to receive(:safe_send).with(:set_api_name)
        allow(deleted_workflow2).to receive(:update).and_return(false)

        # Third workflow succeeds
        allow(deleted_workflow3).to receive(:safe_send).with(:set_api_name)
        allow(deleted_workflow3).to receive(:update).and_return(true)
      end

      it 'logs errors only for failed workflows' do
        expect(Rails.logger).to receive(:info).with(
          'workflow restoration failed - 123 - 2'
        ).once

        worker.send(:restore_deleted_workflows, workflow_ids)
      end
    end

    context 'when safe_send raises an exception' do
      before do
        allow(deleted_workflow1).to receive(:safe_send).with(:set_api_name).and_raise(SecurityError, 'Blocked method')
      end

      it 'allows the exception to bubble up' do
        expect { worker.send(:restore_deleted_workflows, [1]) }.to raise_error(SecurityError, 'Blocked method')
      end
    end

    context 'integration with Workspace.current and scopes' do
      it 'uses the correct scope chain to find deleted workflows' do
        expect(Workspace.current).to receive(:ws_all_workflows).and_return(ws_all_workflows_relation)
        expect(ws_all_workflows_relation).to receive(:deleted_workflows).and_return(deleted_workflows_relation)
        expect(deleted_workflows_relation).to receive(:where).with(id: workflow_ids).and_return([])

        worker.send(:restore_deleted_workflows, workflow_ids)
      end
    end
  end
end

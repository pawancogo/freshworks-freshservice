# frozen_string_literal: true
require 'spec_helper'

RSpec.describe WorkspaceArchivalWorker, type: :worker do
  include RolesConcern
  include WorkspaceHelper

  let(:worker) { described_class.new }
  before_all do
    @primary_ws = Workspace.primary_workspace
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
  end
  before do
    @account.make_current
  end
  describe '#perform' do
    let(:args) { { workspace_display_id: 123 } }

    context '#cancel_approvals' do
      let(:workspace) { double('Workspace', display_id: 123, make_current: true) }

      before do
        allow(@account).to receive_message_chain(:workspaces, :find_by).with(display_id: 123).and_return(workspace)
        worker_methods = [
          :cancel_approvals,
          :rename_groups,
          :update_tkt_templates_eof,
          :update_tkt_templates_eob,
          :reassign_business_calendar_workschedules_to_default,
          :destroy_and_create_primary_email_config,
          :update_dashboards_shared_to_workspace,
          :remove_associated_reference_forms,
          :remove_privileges_from_roles
        ]

        worker_methods.each do |method_name|
          allow(worker).to receive(method_name)
        end    end

      it 'processes the workspace archival' do
        expect(workspace).to receive(:make_current)
        expect(worker).to receive(:cancel_approvals)
        worker.perform(args)
      end
    end

    context 'when workspace is blank' do
      before do
        allow(@account).to receive_message_chain(:workspaces, :find_by).with(display_id: 123).and_return(nil)
      end

      it 'returns early without processing' do
        expect(worker).not_to receive(:cancel_approvals)
        worker.perform(args)
      end
    end

    context 'when exception occurs' do
      let(:error) { StandardError.new('test error') }

      before do
        allow(@account).to receive_message_chain(:workspaces, :find_by).with(display_id: 123).and_raise(error)
      end

      it 'handles exceptions gracefully and logs errors' do
        expect(@account).to receive_message_chain(:workspaces, :find_by).with(display_id: 123)
        expect { worker.perform(args) }.not_to raise_error
      end
    end
  end

  describe '#cancel_approvals' do
    let(:approvals_scope) { double('ApprovalsScope') }
    let(:workspace) { double('Workspace', display_id: 123) }

    before do
      allow(@account).to receive(:approvals).and_return(approvals_scope)
      allow(Workspace).to receive(:current).and_return(workspace)
      allow(worker).to receive(:set_approvable_status)
    end

    context 'when account writes to service' do
      let(:ticket_type_class) { double('TicketTypeClass', name: 'TicketType', table_name: 'ticket_types') }
      let(:request_type_class) { double('RequestTypeClass', name: 'RequestType', table_name: 'request_types') }

      before do
        allow(@account).to receive(:approvals_writes_to_service?).and_return(true)
        stub_const('Itil::Approval::NON_ITIL_TYPES', %w[TicketType RequestType])        # Mock the constants directly
        stub_const('TicketType', ticket_type_class)
        stub_const('RequestType', request_type_class)
      end

      it 'uses NON_ITIL_TYPES for approvable types' do
        expect(worker).to receive(:set_approvable_status).with(ticket_type_class)
        expect(worker).to receive(:set_approvable_status).with(request_type_class)
        approval_scope = double('ApprovalScope')
        allow(approvals_scope).to receive(:where).and_return(approval_scope)
        allow(approval_scope).to receive(:joins).and_return(approval_scope)
        allow(approval_scope).to receive(:update_all_in_batches)

        worker.send(:cancel_approvals)
      end
    end

    context 'when account does not write to service' do
      let(:ticket_type_class) { double('TicketTypeClass', name: 'TicketType', table_name: 'ticket_types') }
      let(:request_type_class) { double('RequestTypeClass', name: 'RequestType', table_name: 'request_types') }
      let(:change_type_class) { double('ChangeTypeClass', name: 'ChangeType', table_name: 'change_types') }

      before do
        allow(@account).to receive(:approvals_writes_to_service?).and_return(false)
        stub_const('Itil::Approval::ALL_APPROVABLE_TYPES', %w[TicketType RequestType ChangeType])        # Mock the constants directly
        stub_const('TicketType', ticket_type_class)
        stub_const('RequestType', request_type_class)
        stub_const('ChangeType', change_type_class)
      end

      it 'uses ALL_APPROVABLE_TYPES for approvable types' do
        expect(Itil::Approval::ALL_APPROVABLE_TYPES).to receive(:each).and_call_original
        expect(worker).to receive(:set_approvable_status).with(ticket_type_class)
        expect(worker).to receive(:set_approvable_status).with(request_type_class)
        expect(worker).to receive(:set_approvable_status).with(change_type_class)
        approval_scope = double('ApprovalScope')
        allow(approvals_scope).to receive(:where).and_return(approval_scope)
        allow(approval_scope).to receive(:joins).and_return(approval_scope)
        allow(approval_scope).to receive(:update_all_in_batches)

        worker.send(:cancel_approvals)
      end
    end
  end

  describe '#remove_associated_reference_forms' do
    let(:workspace) { double('Workspace') }
    let(:service_catalog_reference_form) { double('ServiceCatalogReferenceForm', destroy: true) }

    before do
      allow(workspace).to receive(:service_catalog_reference_form).and_return(service_catalog_reference_form)
    end

    context 'when service_catalog_reference_form exists' do
      it 'destroys the reference form' do
        expect(service_catalog_reference_form).to receive(:destroy)
        worker.send(:remove_associated_reference_forms, workspace)
      end
    end

    context 'when service_catalog_reference_form is blank' do
      it 'returns early without destroying anything for nil and empty array' do
        invalid_blank_values = [nil, []]
        invalid_blank_values.each do |stubbed_form_value|
          allow(workspace).to receive(:service_catalog_reference_form).and_return(stubbed_form_value)
          expect(service_catalog_reference_form).not_to receive(:destroy)
          worker.send(:remove_associated_reference_forms, workspace)
        end
      end
    end

    context 'when destroying reference form fails' do
      before do
        allow(service_catalog_reference_form).to receive(:destroy).and_return(false)
      end

      it 'attempts to destroy the reference form and handles failure gracefully' do
        expect(service_catalog_reference_form).to receive(:destroy).and_return(false)
        # Method should complete successfully even when destroy fails
        result = worker.send(:remove_associated_reference_forms, workspace)
        # Should return the result of destroy (false in this case)
        expect(result).to eq(false)
      end
    end
  end
end

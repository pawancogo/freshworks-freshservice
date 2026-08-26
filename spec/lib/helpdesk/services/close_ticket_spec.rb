# frozen_string_literal: true
require 'spec_helper'

describe Helpdesk::Services::CloseTicket do
  include TicketHelper
  include Itil::ItilModuleHelper
  include Itil::ApprovalsMicroserviceHelper
  context 'Associated Tasks' do
    it 'Complete associated tasks when ticket is closed' do
      ticket = create_ticket
      create_task({taskable_type: ticket.class.name, taskable_id: ticket.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], skip_validation: true})
      described_class.new(ticket, true, :update).do
    end

    it 'Complete associated tasks - error handling' do
      ticket = create_ticket
      create_task({taskable_type: ticket.class.name, taskable_id: ticket.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], skip_validation: true})
      allow_any_instance_of(Task::TaskActionService).to receive(:call).and_raise(StandardError)
      described_class.new(ticket, true, :update).do
    end
  end

  context 'Approvals service' do
    def client_type
      Approvals::V1::Private::Client
    end

    def service_name
      :Private
    end

    def rpc_name
      :CancelRequestedApprovals
    end

    it 'Cancel associated approvals when ticket is closed when approvals_writes_to_service and itsm_cancel_approvals enabled' do
      ticket = create_ticket
      allow_any_instance_of(Account).to receive(:itsm_cancel_approvals?).and_return(true)
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      mocked_response_hash = multi_status_response(response: true)
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      ticket.status = 5
      ticket.save
      described_class.new(ticket, true, :update).do
    end
  end
end

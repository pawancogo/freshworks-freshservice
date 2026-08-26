# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Workflow::ApprovalSetsHelper do
  include ::Ticket::TicketsTestHelper
  include Itil::ApprovalsV2MicroserviceHelper

  before_all do
    ActsAsTenant.current_tenant = @account
  end

  context 'clear wf_event_id and wf_jid' do
    it 'grpc call to clear wf_event_id and wf_jid for approval set succeeds' do
      @ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))

      mocked_response = { success: true }
      allow_any_instance_of(ApprovalSets::V2::Private::Client).to receive(:bulk_update_approvals_set).and_return(mocked_response)

      test_object = Object.new.extend(Workflow::ApprovalSetsHelper)
      expect(Rails.logger).not_to receive(:error)
      params = { filter_attributes: { wf_event_id: [1] }, values_to_update: { wf_event_id: nil, wf_jid: nil } }
      test_object.safe_send(:clear_wf_event_from_approval_sets, params)
      @ticket.destroy
    end

    it 'grpc call to clear wf_event_id and wf_jid for approval set fails with 5XX' do
      @ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))

      error = GRPC::BadStatus.new(GRPC::Core::StatusCodes::UNAVAILABLE)
      response = Approvals::ResponseHandler.new(error, 2, true)
      allow(ApprovalSets::V2::Private::Client).to receive(:bulk_update_approvals_set).and_return(response)
      allow_any_instance_of(::Workflow::Exceptions::ExceptionHandler).to receive(:handle_grpc_failure).and_return(nil)

      test_object = Object.new.extend(Workflow::ApprovalSetsHelper)
      expect(Rails.logger).to receive(:error).at_least(:once)
      params = { filter_attributes: { wf_event_id: [1] }, values_to_update: { wf_event_id: nil, wf_jid: nil } }
      test_object.safe_send(:clear_wf_event_from_approval_sets, params)
      @ticket.destroy
    end
  end
end

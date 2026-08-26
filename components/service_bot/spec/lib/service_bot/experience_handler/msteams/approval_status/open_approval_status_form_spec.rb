# frozen_string_literal: true
require 'spec_helper'
require_relative './open_approval_status_form_payload_helper'
require_relative './open_approval_status_expected_payload_helper'

RSpec.describe ServiceBot::ExperienceHandler::Msteams::ApprovalStatus::OpenApprovalStatusForm do
  include OpenApprovalStatusFormPayloadHelper
  include OpenApprovalStatusExpectedPayloadHelper
  include TicketHelper
  include Itil::ApprovalHelper
  include Itil::ChangeHelper

  let(:obj) { described_class }

  before do
    @account.main_portal_from_cache.make_current
    @agent.make_current
    @ticket = create_ticket(ticket_type: 'Service Request')
  end

  describe '#call' do
    context 'when user is an approver' do
      it 'responds with open approval status form payload' do
        approval = create_service_request_approval(approvable: @ticket, member_id: @agent.id)
        payload = open_approval_status_form_params(email_id: @agent.email, ticket_id: @ticket.display_id, approval_id: approval.id)
        message_payload = obj.new(params: payload).call
        expect(message_payload).to eq(expected_payload(params: { ticket: @ticket, approval: approval }))
      end
    end

    context 'when user is an agent' do
      it 'responds with open approval status form payload' do
        approval = create_service_request_approval(approvable: @ticket, member_id: @agent.id)
        payload = open_approval_status_form_params(email_id: @agent.email, ticket_id: @ticket.display_id)
        message_payload = obj.new(params: payload).call
        expect(message_payload).to eq(expected_payload(params: { ticket: @ticket, approval: approval }))
      end

      it 'responds with all active approvals in payload' do
        approval = create_service_request_approval(approvable: @ticket, member_id: @agent.id)
        create_service_request_approval(approvable: @ticket, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled])
        payload = open_approval_status_form_params(email_id: @agent.email, ticket_id: @ticket.display_id)
        message_payload = obj.new(params: payload).call
        expect(message_payload).to eq(expected_payload(params: { ticket: @ticket, approval: approval }))
      end
    end

    context 'when ticket is already approved' do
      it 'responds with open approval status form payload with already approved message' do
        approval = create_service_request_approval(approvable: @ticket, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], member_id: @agent.id)
        payload = open_approval_status_form_params(email_id: @agent.email, ticket_id: @ticket.display_id)
        message_payload = obj.new(params: payload).call
        expect(message_payload).to eq(expected_payload(params: { payload_type: :already_approved_rejected, ticket: @ticket, approval: approval, already_approved_rejected_msg: "✅ #{I18n.t("answer_bot.templates.already_approved")}",
                                                                 approved_rejected_image: "Approved_Label" }))
      end
    end

    context 'when ticket is already rejected' do
      it 'sends already rejected message' do
        approval = create_service_request_approval(approvable: @ticket, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected], member_id: @agent.id)
        payload = open_approval_status_form_params(email_id: @agent.email, ticket_id: @ticket.display_id)
        message_payload = obj.new(params: payload).call
        expect(message_payload).to eq(expected_payload(params: { payload_type: :already_approved_rejected, ticket: @ticket, approval: approval, already_approved_rejected_msg: "❌ #{I18n.t("answer_bot.templates.already_rejected")}",
                                                                 approved_rejected_image: "Rejected_Label" }))
      end
    end

    context 'when ticket approval is cancelled' do
      it 'sends approval cancelled message' do
        approval = create_service_request_approval(approvable: @ticket, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled])
        payload = open_approval_status_form_params(email_id: @agent.email, ticket_id: @ticket.display_id, approval_id: approval.id)
        message_payload = obj.new(params: payload).call
        expect(message_payload).to eq(expected_payload(params: { payload_type: :approval_cancelled, width: 'small', human_display_id: @ticket.human_display_id }))
      end
    end

    context 'when ticket approval is not requested' do
      it 'sends approval cancelled message' do
        payload = open_approval_status_form_params(email_id: @agent.email, ticket_id: @ticket.display_id)
        message_payload = obj.new(params: payload).call
        expect(message_payload).to eq(expected_payload(params: { payload_type: :approval_cancelled, width: 'small', human_display_id: @ticket.human_display_id }))
      end
    end

    context 'when approval type is provided' do
      it 'responds with provided approval_type' do
        approval = create_service_request_approval(approvable: @ticket, member_id: @agent.id)
        approval.approval_type = Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone)
        approval.save
        payload = open_approval_status_form_params(email_id: @agent.email, ticket_id: @ticket.display_id, approval_id: approval.id)
        message_payload = obj.new(params: payload).call
        expect(message_payload).to eq(expected_payload(params: { ticket: @ticket, approval: approval, approval_type: I18n.t("itil.ticket.approvals.#{Itil::Approval::APPROVAL_TYPES_BY_KEY[approval.approval_type]}") }))
      end
    end

    context 'when approvable type is itil::change' do
      it 'responds with proper approval status response' do
        requester = add_new_user(@account)
        change = create_change({ requester_id: requester.id, planned_start_date: nil, planned_end_date: nil })
        approval = create_approval(approvable: change, member_id: requester.id, delegatee_id: @agent.id)
        requester.make_current
        payload = open_approval_status_form_params(email_id: requester.email, ticket_id: change.display_id, approval_id: approval.id, approvable_type: approval.approvable_type)
        message_payload = obj.new(params: payload).call
        expect(message_payload).to eq(expected_payload(params: { ticket: change, approval: approval }))
      end
    end

    context 'when ticket is not valid' do
      it 'sends invalid ticket message' do
        payload = open_approval_status_form_params(email_id: @agent.email, ticket_id: 1234, approval_id: 1234)
        message_payload = obj.new(params: payload).call
        expect(message_payload).to eq(expected_payload(params: { payload_type: :invalid_ticket, width: 'small'}))
      end
    end

    context 'when ticket is an archived ticket' do
      it 'responds with proper approval status response' do
        allow(Config).to receive(:archival).and_return(Config.new({config: {archive_ticket_after: 0}}))
        allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
        allow_any_instance_of(Account).to receive(:old_tickets_archived?).and_return(true)
        archival_ticket = create_ticket(ticket_type: 'Service Request', status: 5)
        approval = create_service_request_approval(approvable: archival_ticket, member_id: @agent.id)
        Archive::TicketWorker.new.perform(ticket_id: archival_ticket.id)
        payload = open_approval_status_form_params(email_id: @agent.email, ticket_id: archival_ticket.display_id, approval_id: approval.id)
        message_payload = obj.new(params: payload).call
        expect(message_payload).to eq(expected_payload(params: { ticket: archival_ticket, approval: approval }))
      end
    end
  end
end

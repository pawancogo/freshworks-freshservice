# frozen_string_literal: true

require 'spec_helper'
require_relative './approval_actions_helper.rb'

RSpec.describe ServiceBot::ExperienceHandler::Msteams::Approval::OpenApprovalForm do
  include GroupHelper
  include TicketHelper
  include Itil::ApprovalHelper
  include ApprovalActionsHelper
  include ::Itil::ApprovalsMicroserviceHelper

  before { @agent.make_current }
  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  let(:user) do
    add_test_agent(@account, { role: @account.roles.find_by(name: 'Admin')&.id })
  end

  context 'when the user does not have access to the approval' do
    it 'calls unavailable approval' do
      @agent.make_current
      allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::Approval::UnavailableApproval).to receive(:call).and_return('approval unavailable')
      expect(ServiceBot::ExperienceHandler::Msteams::Approval::OpenApprovalForm.new(params: open_approval_form_payload).call).to eq('approval unavailable')
    end
  end

  context 'when agent adds private note to archived ticket' do
    it 'should fail the validation and give relevant error' do
      allow(Config).to receive(:archival).and_return(Config.new({config: {archive_ticket_after: 0}}))
      allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
      allow_any_instance_of(Account).to receive(:old_tickets_archived?).and_return(true)
      archival_ticket = create_ticket(ticket_type: 'Service Request', status: 5)
      approval = create_service_request_approval(approvable: archival_ticket, member_id: add_new_user(@account).id)
      Archive::TicketWorker.new.perform(ticket_id: archival_ticket.id)
      ServiceBot::ExperienceHandler::Msteams::Approval::OpenApprovalForm.new(params: open_approval_form_payload(approval_id: approval.id)).call
    end
  end

  context 'when the user has access to the approval' do
    context 'when the approval status is requested' do
      it 'calls valid approval for valid approval' do
        allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::Approval::ValidApproval).to receive(:call).and_return('valid approval')
        expect(ServiceBot::ExperienceHandler::Msteams::Approval::OpenApprovalForm.new(params: open_approval_form_payload(approval_id: create_approval_for_helpdesk_ticket.id)).call).to eq('valid approval')
      end
    end

    context 'when the approval status is approved' do
      it 'calls valid approval for invalid approval' do
        allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::Approval::InvalidApproval).to receive(:call).and_return('invalid approval')
        expect(ServiceBot::ExperienceHandler::Msteams::Approval::OpenApprovalForm.new(params: open_approval_form_payload(approval_id: create_approval_for_helpdesk_ticket(approval_status: 1).id)).call).to eq('invalid approval')
      end
    end

    context 'when the approval status is rejected' do
      it 'calls valid approval for invalid approval' do
        allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::Approval::InvalidApproval).to receive(:call).and_return('invalid approval')
        expect(ServiceBot::ExperienceHandler::Msteams::Approval::OpenApprovalForm.new(params: open_approval_form_payload(approval_id: create_approval_for_helpdesk_ticket(approval_status: 2).id)).call).to eq('invalid approval')
      end
    end

    context 'when the approval status is cancelled' do
      it 'calls valid approval for invalid approval' do
        allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::Approval::InvalidApproval).to receive(:call).and_return('invalid approval')
        expect(ServiceBot::ExperienceHandler::Msteams::Approval::OpenApprovalForm.new(params: open_approval_form_payload(approval_id: create_approval_for_helpdesk_ticket(approval_status: 3).id)).call).to eq('invalid approval')
      end
    end

    context 'when the approval status is peer_responded' do
      it 'calls valid approval for invalid approval' do
        allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::Approval::InvalidApproval).to receive(:call).and_return('invalid approval')
        expect(ServiceBot::ExperienceHandler::Msteams::Approval::OpenApprovalForm.new(params: open_approval_form_payload(approval_id: create_approval_for_helpdesk_ticket(approval_status: 5).id)).call).to eq('invalid approval')
      end
    end
  end

  describe '#Approvals microservice cases' do

    def client_type
      Approvals::V1::Private::Client
    end

    def service_name
      :Private
    end

    def rpc_name
      :FilterSingleApproval
    end

    before_all do
      @agent.make_current
      Thread.current[:http_user_agent] = 'test user agent'
      @ticket = create_ticket(ticket_type: 'Service Request')
    end

    before(:each) do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
    end

    it 'calls valid approval for valid approval when the approval status is requested' do
      base_resp = scoped_approvals_microservice_base_response(options: { approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]})
      mocked_response_hash = scoped_single_approval_response(response: base_resp)
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::Approval::ValidApproval).to receive(:call).and_return('valid approval')
      expect(ServiceBot::ExperienceHandler::Msteams::Approval::OpenApprovalForm.new(params: open_approval_form_payload(approval_id: base_resp[:id])).call).to eq('valid approval')
    end

    it 'calls invalid approval when the approval status is approved' do
      base_resp = scoped_approvals_microservice_base_response(options: { approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved]})
      mocked_response_hash = scoped_single_approval_response(response: base_resp)
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::Approval::InvalidApproval).to receive(:call).and_return('invalid approval')
      expect(ServiceBot::ExperienceHandler::Msteams::Approval::OpenApprovalForm.new(params: open_approval_form_payload(approval_id: base_resp[:id])).call).to eq('invalid approval')
    end

    it 'calls invalid approval when the approval status is rejected' do
      base_resp = scoped_approvals_microservice_base_response(options: { approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]})
      mocked_response_hash = scoped_single_approval_response(response: base_resp)
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::Approval::InvalidApproval).to receive(:call).and_return('invalid approval')
      expect(ServiceBot::ExperienceHandler::Msteams::Approval::OpenApprovalForm.new(params: open_approval_form_payload(approval_id: base_resp[:id])).call).to eq('invalid approval')
    end

    it 'calls invalid approval when the approval status is cancelled' do
      base_resp = scoped_approvals_microservice_base_response(options: { approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]})
      mocked_response_hash = scoped_single_approval_response(response: base_resp)
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::Approval::InvalidApproval).to receive(:call).and_return('invalid approval')
      expect(ServiceBot::ExperienceHandler::Msteams::Approval::OpenApprovalForm.new(params: open_approval_form_payload(approval_id: base_resp[:id])).call).to eq('invalid approval')
    end

    it 'calls invalid approval when the approval status is peer_responded' do
      base_resp = scoped_approvals_microservice_base_response(options: { approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded]})
      base_resp[:approval_set] = scoped_approval_group_attributes(options: { status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved]})
      mocked_response_hash = scoped_single_approval_response(response: base_resp)
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::Approval::InvalidApproval).to receive(:call).and_return('invalid approval')
      expect(ServiceBot::ExperienceHandler::Msteams::Approval::OpenApprovalForm.new(params: open_approval_form_payload(approval_id: base_resp[:id])).call).to eq('invalid approval')
    end

    it 'calls invalid approval when both approval status and group status are peer_responded' do
      base_resp = scoped_approvals_microservice_base_response(options: { approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded]})
      base_resp[:approval_set] = scoped_approval_group_attributes(options: { status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded]})
      base_resp[:approval_chain] = scoped_approval_chain_attributes(options: { status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]})
      mocked_response_hash = scoped_single_approval_response(response: base_resp)
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::Approval::InvalidApproval).to receive(:call).and_return('invalid approval')
      expect(ServiceBot::ExperienceHandler::Msteams::Approval::OpenApprovalForm.new(params: open_approval_form_payload(approval_id: base_resp[:id])).call).to eq('invalid approval')
    end

    it 'calls unavailable approval when the approval is not available' do
      allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::Approval::UnavailableApproval).to receive(:call).and_return('approval unavailable')
      expect(ServiceBot::ExperienceHandler::Msteams::Approval::OpenApprovalForm.new(params: open_approval_form_payload).call).to eq('approval unavailable')
    end
  end
end

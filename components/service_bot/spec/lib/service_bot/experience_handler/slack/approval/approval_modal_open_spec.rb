# frozen_string_literal: true
require 'spec_helper'
require_relative './approval_payload_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Slack::Approval::ApprovalModalOpen do
  include GroupHelper
  include TicketHelper
  include Itil::ApprovalHelper
  include ApprovalPayloadHelper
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
      allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::Approval::UnavailableApproval).to receive(:call).and_return('approval unavailable')
      expect(ServiceBot::ExperienceHandler::Slack::Approval::ApprovalModalOpen.new(params: open_approval_form_payload_unavailable_approval).call).to eq('approval unavailable')
    end
  end

  context 'when the user tries to perform action on approval of archived ticket' do
    it 'calls unavailable approval with archival validation message' do
      allow(Config).to receive(:archival).and_return(Config.new({config: {archive_ticket_after: 0}}))
      allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
      allow_any_instance_of(Account).to receive(:old_tickets_archived?).and_return(true)
      archival_ticket = create_ticket(ticket_type: 'Service Request', status: 5)
      approval = create_service_request_approval(approvable: archival_ticket, member_id: @agent.id)
      Archive::TicketWorker.new.perform(ticket_id: archival_ticket.id)
      allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::Approval::UnavailableApproval).to receive(:call).and_return(ErrorConstants::ERROR_MESSAGES[:cant_perform_action_on_archived_ticket])
      expect(ServiceBot::ExperienceHandler::Slack::Approval::ApprovalModalOpen.new(params: open_approval_form_payload(approval_id: approval.id)).call).to eq(ErrorConstants::ERROR_MESSAGES[:cant_perform_action_on_archived_ticket])
    end
  end

  context 'when the user has access to the approval' do
    context 'when the approval status is requested' do
      it 'calls valid approval for valid approval' do
        allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::Approval::ValidApproval).to receive(:call).and_return('valid approval')
        expect(ServiceBot::ExperienceHandler::Slack::Approval::ApprovalModalOpen.new(params: open_approval_form_payload(approval_id: create_approval_for_helpdesk_ticket.id)).call).to eq('valid approval')
      end
    end

    context 'when the approval status is approved' do
      it 'calls invalid approval for approved approval' do
        allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::Approval::InvalidApproval).to receive(:call).and_return('invalid approval')
        expect(ServiceBot::ExperienceHandler::Slack::Approval::ApprovalModalOpen.new(params: open_approval_form_payload(approval_id: create_approval_for_helpdesk_ticket(approval_status: 1).id)).call).to eq('invalid approval')
      end
    end

    context 'when the approval status is rejected' do
      it 'calls invalid approval for rejected approval' do
        allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::Approval::InvalidApproval).to receive(:call).and_return('invalid approval')
        expect(ServiceBot::ExperienceHandler::Slack::Approval::ApprovalModalOpen.new(params: open_approval_form_payload(approval_id: create_approval_for_helpdesk_ticket(approval_status: 2).id)).call).to eq('invalid approval')
      end
    end

    context 'when the approval status is cancelled' do
      it 'calls invalid approval for cancelled approval' do
        allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::Approval::InvalidApproval).to receive(:call).and_return('cancelled approval')
        expect(ServiceBot::ExperienceHandler::Slack::Approval::ApprovalModalOpen.new(params: open_approval_form_payload(approval_id: create_approval_for_helpdesk_ticket(approval_status: 3).id)).call).to eq('cancelled approval')
      end
    end

    context 'when the approval status is peer_responded' do
      it 'calls invalid approval for cancelled approval' do
        allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::Approval::InvalidApproval).to receive(:call).and_return('peer_responded approval')
        expect(ServiceBot::ExperienceHandler::Slack::Approval::ApprovalModalOpen.new(params: open_approval_form_payload(approval_id: create_approval_for_helpdesk_ticket(approval_status: 5).id)).call).to eq('peer_responded approval')
      end
    end
  end

  describe 'Approvals microservice cases' do

    def rpc_name
      :FilterSingleApproval
    end

    def client_type
      Approvals::V1::Private::Client
    end

    def service_name
      :Private
    end

    before(:each) do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      Thread.current[:http_user_agent] = 'test user agent'
    end

    it 'calls valid approval when approval status is requested' do
      allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::Approval::ValidApproval).to receive(:call).and_return('valid approval')
      base_resp = scoped_approvals_microservice_base_response(options: { approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]})
      mocked_response_hash = scoped_single_approval_response(response: base_resp)
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      expect(ServiceBot::ExperienceHandler::Slack::Approval::ApprovalModalOpen.new(params: open_approval_form_payload(approval_id: base_resp[:id])).call).to eq('valid approval')
    end

    it 'calls invalid approval when the approval status is approved' do
      base_resp = scoped_approvals_microservice_base_response(options: { approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved]})
      mocked_response_hash = scoped_single_approval_response(response: base_resp)
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::Approval::InvalidApproval).to receive(:call).and_return('invalid approval')
      expect(ServiceBot::ExperienceHandler::Slack::Approval::ApprovalModalOpen.new(params: open_approval_form_payload(approval_id: base_resp[:id])).call).to eq('invalid approval')
    end

    it 'calls invalid approval when the approval status is rejected' do
      base_resp = scoped_approvals_microservice_base_response(options: { approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]})
      base_resp[:approval_set] = scoped_approval_group_attributes(options: { status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]})
      mocked_response_hash = scoped_single_approval_response(response: base_resp)
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::Approval::InvalidApproval).to receive(:call).and_return('invalid approval')
      expect(ServiceBot::ExperienceHandler::Slack::Approval::ApprovalModalOpen.new(params: open_approval_form_payload(approval_id: base_resp[:id])).call).to eq('invalid approval')
    end

    it 'calls invalid approval when the approval status is cancelled' do
      base_resp = scoped_approvals_microservice_base_response(options: { approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]})
      base_resp[:approval_set] = scoped_approval_group_attributes(options: { status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]})
      mocked_response_hash = scoped_single_approval_response(response: base_resp)
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::Approval::InvalidApproval).to receive(:call).and_return('invalid approval')
      expect(ServiceBot::ExperienceHandler::Slack::Approval::ApprovalModalOpen.new(params: open_approval_form_payload(approval_id: base_resp[:id])).call).to eq('invalid approval')
    end

    it 'calls invalid approval when the approval status is peer_responded' do
      base_resp = scoped_approvals_microservice_base_response(options: { approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded]})
      base_resp[:approval_set] = scoped_approval_group_attributes(options: { status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved]})
      mocked_response_hash = scoped_single_approval_response(response: base_resp)
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::Approval::InvalidApproval).to receive(:call).and_return('invalid approval')
      expect(ServiceBot::ExperienceHandler::Slack::Approval::ApprovalModalOpen.new(params: open_approval_form_payload(approval_id: base_resp[:id])).call).to eq('invalid approval')
    end

    it 'calls invalid approval when both approval status and group status is peer_responded' do
      base_resp = scoped_approvals_microservice_base_response(options: { approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded]})
      base_resp[:approval_set] = scoped_approval_group_attributes(options: { status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded]})
      base_resp[:approval_chain] = scoped_approval_chain_attributes(options: { status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved]})
      mocked_response_hash = scoped_single_approval_response(response: base_resp)
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::Approval::InvalidApproval).to receive(:call).and_return('invalid approval')
      expect(ServiceBot::ExperienceHandler::Slack::Approval::ApprovalModalOpen.new(params: open_approval_form_payload(approval_id: base_resp[:id])).call).to eq('invalid approval')
    end

    it 'calls invalid approval when the approval is not available' do
      mocked_response_hash = scoped_single_approval_response
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::Approval::UnavailableApproval).to receive(:call).and_return('unavailable approval')
      expect(ServiceBot::ExperienceHandler::Slack::Approval::ApprovalModalOpen.new(params: open_approval_form_payload(approval_id: 123)).call).to eq('unavailable approval')
    end

  end
end

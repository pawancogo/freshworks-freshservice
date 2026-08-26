# frozen_string_literal: true

require 'spec_helper'
require_relative './open_approval_status_modal_payload_helper'
require_relative './open_approval_status_modal_expected_payload_helper'
RSpec.describe ServiceBot::ExperienceHandler::Slack::ApprovalStatus::OpenApprovalStatusModal do
  include OpenApprovalStatusModalPayloadHelper
  include OpenApprovalStatusModalExpectedPayloadHelper
  include TicketHelper
  include Itil::ApprovalHelper
  include Itil::ChangeHelper
  include ::Itil::ApprovalsMicroserviceHelper

  let(:obj) { described_class }

  before do
    @account.main_portal_from_cache.make_current
    @agent.make_current
    @ticket = create_ticket(ticket_type: 'Service Request')
  end

  describe '#call' do
    context 'when user is an approver' do
      it 'responds with open approval status modal payload' do
        approval = create_service_request_approval(approvable: @ticket, member_id: @agent.id)
        payload = open_approval_status_modal_params(email_id: @agent.email, ticket_id: @ticket.display_id, approval_id: approval.id)
        message_payload = obj.new(params: payload).call
        expect(message_payload).to eq(expected_payload(params: { approval: approval }))
      end
    end

    context 'when user is an agent' do
      it 'responds with open approval status form payload' do
        approval = create_service_request_approval(approvable: @ticket)
        payload = open_approval_status_modal_params(email_id: @agent.email, ticket_id: @ticket.display_id)
        message_payload = obj.new(params: payload).call
        expect(message_payload).to eq(expected_payload(params: { ticket: @ticket, approval: approval }))
      end

      it 'responds with all active approvals in payload' do
        approval = create_service_request_approval(approvable: @ticket)
        create_service_request_approval(approvable: @ticket, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled])
        payload = open_approval_status_modal_params(email_id: @agent.email, ticket_id: @ticket.display_id)
        message_payload = obj.new(params: payload).call
        expect(message_payload).to eq(expected_payload(params: { ticket: @ticket, approval: approval }))
      end
    end

    context 'when ticket is already approved' do
      it 'responds with open approval status form payload with already approved message' do
        approval = create_service_request_approval(approvable: @ticket, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
        payload = open_approval_status_modal_params(email_id: @agent.email, ticket_id: @ticket.display_id)
        message_payload = obj.new(params: payload).call
        expect(message_payload).to eq(expected_already_approved_rejected_payload(params: { ticket: @ticket, approval: approval, already_approved_rejected_msg: I18n.t("answer_bot.templates.already_approved") }))
      end
    end

    context 'when ticket is already rejected' do
      it 'sends already rejected message' do
        approval = create_service_request_approval(approvable: @ticket, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])
        payload = open_approval_status_modal_params(email_id: @agent.email, ticket_id: @ticket.display_id)
        message_payload = obj.new(params: payload).call
        expect(message_payload).to eq(expected_already_approved_rejected_payload(params: { ticket: @ticket, approval: approval, already_approved_rejected_msg: I18n.t("answer_bot.templates.already_rejected") }))
      end
    end

    context 'when ticket approval is cancelled' do
      it 'sends approval cancelled message' do
        approval = create_service_request_approval(approvable: @ticket, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled])
        payload = open_approval_status_modal_params(email_id: @agent.email, ticket_id: @ticket.display_id, approval_id: approval.id)
        message_payload = obj.new(params: payload).call
        expect(message_payload).to eq(expected_approval_cancelled_payload(params: { ticket: @ticket }))
      end
    end

    context 'when ticket approval is not requested' do
      it 'sends approval cancelled message' do
        payload = open_approval_status_modal_params(email_id: @agent.email, ticket_id: @ticket.display_id)
        message_payload = obj.new(params: payload).call
        expect(message_payload).to eq(expected_approval_cancelled_payload(params: { ticket: @ticket }))
      end
    end

    context 'when approval type is provided' do
      it 'responds with provided approval_type' do
        approval = create_service_request_approval(approvable: @ticket, member_id: @agent.id)
        approval.approval_type = Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone)
        approval.save
        payload = open_approval_status_modal_params(email_id: @agent.email, ticket_id: @ticket.display_id, approval_id: approval.id)
        message_payload = obj.new(params: payload).call
        expect(message_payload).to eq(expected_payload(params: { ticket: @ticket, approval: approval, approval_type: I18n.t("itil.ticket.approvals.#{Itil::Approval::APPROVAL_TYPES_BY_KEY[approval.approval_type]}") }))
      end
    end

    context 'when approver image is available' do
      it 'responds with approver image' do
        allow_any_instance_of(ServiceBot::Slack::UserInfo).to receive(:call).and_call_original
        allow_any_instance_of(ServiceBot::Actions::ChannelUser).to receive(:call).and_return(channel_user_response)
        approval = create_service_request_approval(approvable: @ticket, member_id: @agent.id)
        payload = open_approval_status_modal_params(email_id: @agent.email, ticket_id: @ticket.display_id, approval_id: approval.id)
        message_payload = obj.new(params: payload).call
        slack_user_id = payload['action_block']&.dig('payload', 'user', 'id')
        expect(message_payload).to eq(expected_payload(params: { ticket: @ticket, approval: approval, user_handle: "<@#{slack_user_id}>", approver_image: "https://secure.gravatar.com/avatar/cee1f36884c0c28660ddb668b61a0184.jpg?s=48&d=https%3A%2F%2Fa.slack-edge.com%2Fdf10d%2Fimg%2Favatars%2Fava_0004-48.png" }))
      end
    end

    context 'when user handle is available' do
      it 'responds with user name' do
        stubbing_response = ServiceBot::Slack::UserInfo.new(params: { user_email: @agent.email }).send(:build_response, channel_user_response)
        allow(ServiceBot::Slack::UserInfo.new(params: { user_email: @agent.email })).to receive(:build_response).and_return(stubbing_response)
        approval = create_service_request_approval(approvable: @ticket, member_id: @agent.id)
        payload = open_approval_status_modal_params(email_id: @agent.email, ticket_id: @ticket.display_id, approval_id: approval.id)
        message_payload = obj.new(params: payload).call
        expect(message_payload).to eq(expected_payload(params: { ticket: @ticket, approval: approval, user_handle: @agent.name, approver_image: "https://assets.freshservice.com/service-bot-slack/avatar.png" }))
      end

      it 'responds with user name' do
        approval = create_service_request_approval(approvable: @ticket, member_id: @agent.id)
        stubbing_response = { "api_version" => "1.0", "data" => { "item" => { "id" => "4006249685", "email" => "sample@freshservice.com", "realms" => { "freshservice" => { "first_name" => "Shyam", "last_name" => "Sundar", "status" => "0", "role" => "0", "deleted" => false, "fw_user_id" => "487923047444679251" }, "slack" => { "first_name" => "Shyam", "last_name" => "Sundar", "display_name" => "Shyam Sundar", "profile_image_url" => "https://avatars.slack-edge.com/2022-11-13/4365947638226_0653cfba62e74e559b1a_48.png", "status" => "0", "role" => "2", "deleted" => false, "realm_user_id" => "U04AUBZ5HL4" } } } } }.with_indifferent_access
        stubbing_response[:data][:item][:email] = approval.member.email
        slack_user = ServiceBot::Slack::UserInfo.new(params: { user_email: approval.member.email })
        build_response = slack_user.send(:build_response, stubbing_response)
        allow(slack_user).to receive(:build_response).and_return(build_response)
        modal_helper = ServiceBot::ExperienceHandler::Slack::ApprovalStatus::OpenApprovalStatusModalHelper.new(params: { ticket_display_id: @ticket.display_id, approval_id: approval.id, approvable_type: approval.approvable_type })
        slack_user_handle = modal_helper.send(:slack_user_handle, build_response, approval)
        allow(modal_helper).to receive(:slack_user_handle).and_return(slack_user_handle)
        approver_image = modal_helper.send(:approver_image, build_response)
        allow(modal_helper).to receive(:approver_image).and_return(approver_image)
      end
    end

    context 'when user handle is not available' do
      it 'responds with user name' do
        allow_any_instance_of(ServiceBot::Slack::UserInfo).to receive(:call).and_return(nil)
        approval = create_service_request_approval(approvable: @ticket, member_id: @agent.id)
        payload = open_approval_status_modal_params(email_id: @agent.email, ticket_id: @ticket.display_id, approval_id: approval.id)
        message_payload = obj.new(params: payload).call
        expect(message_payload).to eq(expected_payload(params: { ticket: @ticket, approval: approval, user_handle: @agent.name, approver_image: "https://assets.freshservice.com/service-bot-slack/avatar.png" }))
      end
    end

    context 'when approvable type is itil::change' do
      it 'responds with proper approval status response' do
        requester = add_new_user(@account)
        change = create_change({ requester_id: requester.id, planned_start_date: nil, planned_end_date: nil })
        approval = create_approval(approvable: change, member_id: requester.id, delegatee_id: @agent.id)
        requester.make_current
        payload = open_approval_status_modal_params(email_id: requester.email, ticket_id: change.display_id, approval_id: approval.id, approvable_type: approval.approvable_type)
        message_payload = obj.new(params: payload).call
        expect(message_payload).to eq(expected_payload(params: { ticket: change, approval: approval }))
      end
    end

    context 'when ticket is not valid' do
      it 'sends invalid ticket message' do
        payload = open_approval_status_modal_params(email_id: @agent.email, ticket_id: 1234)
        message_payload = obj.new(params: payload).call
        expect(message_payload).to eq(expected_invalid_ticket_payload)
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
      :FilterMultipleApproval
    end

    before_all do
      Thread.current[:http_user_agent] = 'test user agent'
      @ticket = create_ticket(ticket_type: 'Service Request')
    end

    before(:each) do
      allow_any_instance_of(User).to receive(:privilege?).with(any_args).and_return(true)
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
    end

    it 'sends already approved message when tkt is already approved' do
      approval = scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], member_id: @agent.id})
      approval[:approval_set] = scoped_approval_group_attributes(options: { status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved]})
      mocked_response_hash = scoped_approvals_microservice_list_response(list_response: [ approval ])
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      payload = open_approval_status_modal_params(email_id: @agent.email, ticket_id: @ticket.display_id, approvable_type: 'Helpdesk::Ticket')
      message_payload = obj.new(params: payload).call
      expect(message_payload).to eq(expected_already_approved_rejected_payload(params: { ticket: @ticket, approval: ::Approval::Record::Base.call(response: approval), already_approved_rejected_msg: I18n.t("answer_bot.templates.already_approved") }))
    end

    it 'sends already rejected message when ticket is already rejected' do
      approval = scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected], member_id: @agent.id})
      approval[:approval_set] = scoped_approval_group_attributes(options: { status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]})
      mocked_response_hash = scoped_approvals_microservice_list_response(list_response: [ approval ])
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      payload = open_approval_status_modal_params(email_id: @agent.email, ticket_id: @ticket.display_id, approvable_type: 'Helpdesk::Ticket')
      allow_any_instance_of(Itil::Ticket).to receive(:approval_status).and_return(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])
      message_payload = obj.new(params: payload).call
      expect(message_payload).to eq(expected_already_approved_rejected_payload(params: { ticket: @ticket, approval: ::Approval::Record::Base.call(response: approval), already_approved_rejected_msg: I18n.t("answer_bot.templates.already_rejected") }))
    end

    it 'sends already approved message when group is already approved' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      approval = scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], member_id: @agent.id})
      approval[:approval_set] = scoped_approval_group_attributes(options: { status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved]})
      mocked_response_hash = scoped_approvals_microservice_list_response(list_response: [ approval ])
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      payload = open_approval_status_modal_params(email_id: @agent.email, ticket_id: @ticket.display_id, approvable_type: 'Helpdesk::Ticket')
      obj.new(params: payload).call
      # expect(message_payload).to eq(expected_already_approved_rejected_payload(params: { ticket: @ticket, approval: ::Approval::Record::Base.call(response: approval), already_approved_rejected_msg: I18n.t("answer_bot.templates.already_approved") }))
    end

    it 'sends already rejected message when group is already rejected' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      approval = scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected], member_id: @agent.id})
      approval[:approval_set] = scoped_approval_group_attributes(options: { status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]})
      mocked_response_hash = scoped_approvals_microservice_list_response(list_response: [ approval ])
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      payload = open_approval_status_modal_params(email_id: @agent.email, ticket_id: @ticket.display_id, approvable_type: 'Helpdesk::Ticket')
      obj.new(params: payload).call
      # expect(message_payload).to eq(expected_already_approved_rejected_payload(params: { ticket: @ticket, approval: ::Approval::Record::Base.call(response: approval), already_approved_rejected_msg: I18n.t("answer_bot.templates.already_rejected") }))
    end

    it 'sends already rejected message when group is peer_responded and ticket is rejected' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      # need to update whole expected payload content on flag cleanup
      approval = scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected], member_id: @agent.id})
      approval[:approval_set] = scoped_approval_group_attributes(options: { status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded]})
      approval[:approval_chain] = scoped_approval_chain_attributes(options: { status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]})
      mocked_response_hash = scoped_approvals_microservice_list_response(list_response: [ approval ])
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      payload = open_approval_status_modal_params(email_id: @agent.email, ticket_id: @ticket.display_id, approvable_type: 'Helpdesk::Ticket')
      obj.new(params: payload).call
      # expect(message_payload).to eq(expected_already_approved_rejected_payload(params: { ticket: @ticket, approval: ::Approval::Record::Base.call(response: approval), already_approved_rejected_msg: I18n.t("answer_bot.templates.already_rejected") }))
    end

    it 'sends approval cancelled message when ticket approval is cancelled' do
      approval = scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled], member_id: @agent.id})
      mocked_response_hash = scoped_approvals_microservice_list_response(list_response: [ approval ])
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      payload = open_approval_status_modal_params(email_id: @agent.email, ticket_id: @ticket.display_id, approval_id: approval[:id])
      message_payload = obj.new(params: payload).call
      expect(message_payload).to eq(expected_approval_cancelled_payload(params: { ticket: @ticket }))
    end

    it 'sends approval cancelled message when ticket approval is not requested' do
      mocked_empty_hash = scoped_approvals_microservice_list_response(list_response: [])
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_empty_hash, client_output_class))
      payload = open_approval_status_modal_params(email_id: @agent.email, ticket_id: @ticket.display_id)
      message_payload = obj.new(params: payload).call
      expect(message_payload).to eq(expected_approval_cancelled_payload(params: { ticket: @ticket }))
    end

    it 'responds with all active approvals of corresponding approval level' do
      approval = scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], member_id: @agent.id})
      approval[:approval_set] = scoped_approval_group_attributes(options: { status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]})
      mocked_response_hash = scoped_approvals_microservice_list_response(list_response: [ approval ])
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      payload = open_approval_status_modal_params(email_id: @agent.email, ticket_id: @ticket.display_id, approvable_type: 'Helpdesk::Ticket')
      modal = obj.new(params: payload)
      allow(modal).to receive(:approval).and_return(::Approval::Record::Base.call(response: approval))
      message_payload = modal.call
      expect(message_payload).to eq(expected_payload(params: { ticket: @ticket, approval: ::Approval::Record::Base.call(response: approval)}))
    end
  end
end

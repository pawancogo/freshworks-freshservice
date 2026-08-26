# frozen_string_literal: true
require 'spec_helper'
require_relative './approval_payload_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Slack::Approval::ApprovalAction do
  include GroupHelper
  include TicketHelper
  include Itil::ApprovalHelper
  include ApprovalPayloadHelper
  include Itil::ChangeHelper
  include ::Itil::ApprovalsMicroserviceHelper

  let(:user) do
    add_test_agent(@account, { role: @account.roles.find_by(name: 'Admin')&.id })
  end

  before do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
    allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(proxy_obj)
  end

  context 'when approval action is invalid' do
    context 'when approval is already completed state' do
      it 'returns updated approval detail card' do
        allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(false)
        expect_any_instance_of(ServiceBot::Actions::SlackHooks).to receive(:call).once
        allow_any_instance_of(ServiceBot::Slack::UserInfo).to receive(:call).and_return({ user_handle: "@test_user" })
        current_approval = create_approval_for_helpdesk_ticket(approval_status: 2)
        expect(ServiceBot::ExperienceHandler::Slack::Approval::ApprovalAction.new(params: approval_action_payload(action_id: 'FS_SERVICE_BOT_SLACK_APPROVAL_APPROVE_IN_DM', approval_id: current_approval.id)).call).to eq(expected_payload(params: { response_type: :completed_approval_response_payload, approval: current_approval }))
      end
    end
  end

  context 'when approval_action is valid' do
    it 'saves approval for approve action and returns approval action success card' do
      expect_any_instance_of(ServiceBot::Actions::SlackHooks).to receive(:call).once
      allow_any_instance_of(ServiceBot::Slack::UserInfo).to receive(:call).and_return({ user_handle: "@test_user" })
      current_approval = create_approval_for_helpdesk_ticket
      expect(ServiceBot::ExperienceHandler::Slack::Approval::ApprovalAction.new(params: approval_action_payload(action_id: 'FS_SERVICE_BOT_SLACK_APPROVAL_APPROVE_IN_DM', approval_id: current_approval.id)).call).to eq(expected_payload(params: { response_type: :approval_action_success_response_payload, approval: current_approval }))
    end

    it 'saves approval for reject action and returns approval action success card' do
      expect_any_instance_of(ServiceBot::Actions::SlackHooks).to receive(:call).once
      allow_any_instance_of(ServiceBot::Slack::UserInfo).to receive(:call).and_return({ user_handle: "@test_user" })
      current_approval = create_approval_for_helpdesk_ticket
      expect(ServiceBot::ExperienceHandler::Slack::Approval::ApprovalAction.new(params: approval_action_payload(action_id: 'FS_SERVICE_BOT_SLACK_APPROVAL_REJECT_IN_DM', approval_id: current_approval.id)).call).to eq(expected_payload(params: { response_type: :approval_reject_action_success_response_payload, approval: current_approval }))
    end

    it 'saves approval and returns approval action success card for change ticket type' do
      expect_any_instance_of(ServiceBot::Actions::SlackHooks).to receive(:call).once
      allow_any_instance_of(ServiceBot::Services::SaveApprovalAction).to receive(:update_approval).and_return(true)
      allow_any_instance_of(ServiceBot::Slack::UserInfo).to receive(:call).and_return({ user_handle: "@test_user" })
      current_approval = create_approval_for_itil_change
      expect(ServiceBot::ExperienceHandler::Slack::Approval::ApprovalAction.new(params: approval_action_payload(action_id: 'FS_SERVICE_BOT_SLACK_APPROVAL_APPROVE_IN_DM', approval_id: current_approval.id)).call).to eq(expected_payload(params: { response_type: :approval_action_success_response_payload, approval: current_approval }))
    end

    it 'returns retry message when approval save action fails' do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(false)
      current_approval = create_approval_for_helpdesk_ticket
      allow_any_instance_of(ServiceBot::Services::SaveApprovalAction).to receive(:update_approval).and_return(false)
      expect(ServiceBot::ExperienceHandler::Slack::Approval::ApprovalAction.new(params: approval_action_payload(action_id: 'FS_SERVICE_BOT_SLACK_APPROVAL_APPROVE_IN_DM', approval_id: current_approval.id)).call).to eq(expected_payload(params: { response_type: :save_action_failure_response }))
    end
  end

  context 'when approval action is performed from home tab' do
    it 'when approval is already completed state returns already completed modal and does not update the underlying the card' do
      expect_any_instance_of(ServiceBot::Actions::SlackHooks).to receive(:call).never
      allow_any_instance_of(ServiceBot::Slack::UserInfo).to receive(:call).and_return({ user_handle: "@test_user" })
      current_approval = create_approval_for_helpdesk_ticket(approval_status: 2)
      approval_action = ServiceBot::ExperienceHandler::Slack::Approval::ApprovalAction.new(params: approval_action_payload(action_id: 'FS_SERVICE_BOT_SLACK_APPROVAL_APPROVE_IN_DM', approval_id: current_approval.id, is_home_tab: true))
      expect(approval_action.call).to eq(expected_payload(params: { response_type: :completed_approval_response_home_tab_payload, approval: current_approval }))
    end

    it 'returns approval action success card and does not update the underlying the card' do
      expect_any_instance_of(ServiceBot::Actions::SlackHooks).to receive(:call).never
      allow_any_instance_of(ServiceBot::Slack::UserInfo).to receive(:call).and_return({ user_handle: "@test_user" })
      current_approval = create_approval_for_helpdesk_ticket
      expect(ServiceBot::ExperienceHandler::Slack::Approval::ApprovalAction.new(params: approval_action_payload(action_id: 'FS_SERVICE_BOT_SLACK_APPROVAL_APPROVE_IN_DM', approval_id: current_approval.id, is_home_tab: true)).call).to eq(expected_payload(params: { response_type: :approval_action_success_response_hometab_payload, approval: current_approval }))
    end
  end

  context 'when approval_action is valid' do
    it 'saves approval and returns approval action success card for change ticket type and requester' do
      expect_any_instance_of(ServiceBot::Actions::SlackHooks).to receive(:call).once
      allow_any_instance_of(ServiceBot::Services::SaveApprovalAction).to receive(:update_approval).and_return(true)
      allow_any_instance_of(ServiceBot::Slack::UserInfo).to receive(:call).and_return({ user_handle: "@test_user" })
      requester = add_new_user(@account).make_current
      current_approval = create_approval_for_itil_change(delegatee: requester)
      expect(ServiceBot::ExperienceHandler::Slack::Approval::ApprovalAction.new(params: approval_action_payload(action_id: 'FS_SERVICE_BOT_SLACK_APPROVAL_APPROVE_IN_DM', approval_id: current_approval.id)).call).to eq(expected_payload(params: { response_type: :approval_action_success_response_payload, approval: current_approval }))
    end
  end

  describe 'Approvals microservice cases' do

    def rpc_name
      :UpdateApproval
    end

    def client_type
      Approvals::V1::Private::Client
    end

    def service_name
      :Private
    end

    before_all do
      Thread.current[:http_user_agent] = 'test user agent'
      @ticket = create_ticket(ticket_type: 'Service Request')
    end

    before(:each) do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).with(any_args).and_return(true)
    end

    it 'should return updated approval detail card when approval is in already completed state' do
      approval = ::Approval::Record::Base.call(response: scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected], user_id: @agent.id}))
      allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::ApprovalFinder).to receive(:approval).and_return(approval)
      allow_any_instance_of(::Approval::ApprovalActionService).to receive(:call)
              .and_return(instance_double('Approvals::V1::ResponseHandler', success?: false, response: approval_completed_validation_message ))
      expect(ServiceBot::ExperienceHandler::Slack::Approval::ApprovalAction.new(params: approval_action_payload(action_id: 'FS_SERVICE_BOT_SLACK_APPROVAL_APPROVE_IN_DM', approval_id: approval.id)).call).to eq(expected_payload(params: { response_type: :completed_approval_response_payload, approval: approval }))
    end

    it 'saves approval for approve action and returns approval action success card' do
      approval = ::Approval::Record::Base.call(response: scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], user_id: @agent.id}))
      allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::ApprovalFinder).to receive(:approval).and_return(approval)
      mocked_response_hash = private_update_approval_microservice_response(response: private_approval_microservice_base_response(user: @agent))
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      expect(ServiceBot::ExperienceHandler::Slack::Approval::ApprovalAction.new(params: approval_action_payload(action_id: 'FS_SERVICE_BOT_SLACK_APPROVAL_APPROVE_IN_DM', approval_id: approval.id)).call).to eq(expected_payload(params: { response_type: :approval_action_success_response_payload, approval: approval }))
    end

    it 'saves approval for reject action and returns approval action success card' do
      approval = ::Approval::Record::Base.call(response: scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected], user_id: @agent.id}))
      allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::ApprovalFinder).to receive(:approval).and_return(approval)
      mocked_response_hash = private_update_approval_microservice_response(response: private_approval_microservice_base_response(user: @agent))
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      expect(ServiceBot::ExperienceHandler::Slack::Approval::ApprovalAction.new(params: approval_action_payload(action_id: 'FS_SERVICE_BOT_SLACK_APPROVAL_REJECT_IN_DM', approval_id: approval.id)).call).to eq(expected_payload(params: { response_type: :approval_reject_action_success_response_payload, approval: approval }))
    end

    it 'returns retry message when approval save action fails' do
      approval = ::Approval::Record::Base.call(response: scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected], user_id: @agent.id}))
      allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::ApprovalFinder).to receive(:approval).and_return(approval)
      allow_any_instance_of(::Approval::ApprovalActionService).to receive(:call)
              .and_return(instance_double('Approvals::V1::ResponseHandler', success?: false, response: { code: 'internal_error', message: "We're sorry, but something went wrong" } ))
      expect(ServiceBot::ExperienceHandler::Slack::Approval::ApprovalAction.new(params: approval_action_payload(action_id: 'FS_SERVICE_BOT_SLACK_APPROVAL_APPROVE_IN_DM', approval_id: approval.id)).call).to eq(expected_payload(params: { response_type: :save_action_failure_response }))
    end
  end
end

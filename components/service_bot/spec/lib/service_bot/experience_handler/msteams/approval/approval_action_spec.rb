# frozen_string_literal: true

require 'spec_helper'
require_relative './approval_actions_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Msteams::Approval::ApprovalAction do
  include GroupHelper
  include TicketHelper
  include Itil::ApprovalHelper
  include ApprovalActionsHelper
  include Itil::ChangeHelper
  include ::Itil::ApprovalsMicroserviceHelper

  before { @agent.make_current }
  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  let(:user) do
    add_test_agent(@account, { role: @account.roles.find_by(name: 'Admin')&.id })
  end

  context 'when approval action is invalid' do
    context 'when approval is already in completed state' do
      it 'returns updated approval detail card' do
        current_approval = create_approval_for_helpdesk_ticket(approval_status: 2)
        allow_any_instance_of(Itil::Approval).to receive(:generate_jwt_token).and_return('sample_token')
        expect(ServiceBot::ExperienceHandler::Msteams::Approval::ApprovalAction.new(params: approval_action_payload(action_id: 'FS_SERVICE_BOT_MSTEAMS_APPROVAL_APPROVE_IN_DM', approval_id: current_approval.id)).call).to eq(expected_update_card_payload(params: { response_type: :completed_approval_response_payload, approval: current_approval }))
      end
    end

    context 'when reject approval does not contain a valid remark' do
      it 'calls reject approval form' do
        allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::Approval::RejectForm).to receive(:call).and_return('invalid reject remark')
        expect(ServiceBot::ExperienceHandler::Msteams::Approval::ApprovalAction.new(params: approval_action_payload(action_id: 'FS_SERVICE_BOT_MSTEAMS_APPROVAL_REJECT_IN_DM', approval_id: create_approval_for_helpdesk_ticket.id)).call).to eq('invalid reject remark')
      end
    end
  end

  context 'when approval_action is valid' do
    context 'when context_enhancement_in_ticket_view is enabled' do
      it 'saves approval and returns approval action success card when delegatee is not the current user' do
        stub_context_enhancement_feature
        allow_any_instance_of(Itil::Approval).to receive(:public_url).and_return("https://localhost.freshgenie.com/public/approvals/token?value=dummy")
        ticket = create_ticket({ requester_id: user.id, status: 5 }, create_group(@account, { name: 'Support' }))
        current_approval = create_service_request_approval(approvable: ticket, member_id: @agent.id, delegatee_id: user.id)
        expect(ServiceBot::ExperienceHandler::Msteams::Approval::ApprovalAction.new(params: approval_action_payload(action_id: 'FS_SERVICE_BOT_MSTEAMS_APPROVAL_APPROVE_IN_DM', approval_id: current_approval.id)).call).to eq(expected_update_card_payload(params: { response_type: :context_enhancement_approval_action_success_response_payload, approval: current_approval }))
        unstub_context_enhancement_feature
      end

      it 'returns updated approval detail card for change ticket type' do
        stub_context_enhancement_feature
        allow_any_instance_of(ServiceBot::Services::SaveApprovalAction).to receive(:update_approval).and_return(true)
        current_approval = create_approval_for_itil_change
        allow_any_instance_of(Itil::Approval).to receive(:generate_jwt_token).and_return('sample_token')
        expect(ServiceBot::ExperienceHandler::Msteams::Approval::ApprovalAction.new(params: approval_action_payload(action_id: 'FS_SERVICE_BOT_MSTEAMS_APPROVAL_APPROVE_IN_DM', approval_id: current_approval.id)).call).to eq(expected_update_card_payload(params: { response_type: :approval_action_success_response_change_ticket, approval: current_approval }))
        unstub_context_enhancement_feature
      end

      it 'returns retry message when approval save action fails' do
        stub_context_enhancement_feature
        current_approval = create_approval_for_helpdesk_ticket
        allow_any_instance_of(ServiceBot::Services::SaveApprovalAction).to receive(:update_approval).and_return(false)
        expect(ServiceBot::ExperienceHandler::Msteams::Approval::ApprovalAction.new(params: approval_action_payload(action_id: 'FS_SERVICE_BOT_MSTEAMS_APPROVAL_APPROVE_IN_DM', approval_id: current_approval.id)).call).to eq(expected_payload(params: { response_type: :save_action_failure_response }))
        unstub_context_enhancement_feature
      end

      it 'saves approval and returns action success card' do
        stub_context_enhancement_feature
        current_approval = create_approval_for_helpdesk_ticket
        allow_any_instance_of(Itil::Approval).to receive(:generate_jwt_token).and_return('sample_token')
        expect(ServiceBot::ExperienceHandler::Msteams::Approval::ApprovalAction.new(params: approval_action_payload(action_id: 'FS_SERVICE_BOT_MSTEAMS_APPROVAL_APPROVE_IN_DM', approval_id: current_approval.id)).call).to eq(expected_update_card_payload(params: { response_type: :context_enhancement_approval_action_success_response_payload, approval: current_approval }))
        unstub_context_enhancement_feature
      end
    end

    context 'when context_enhancement_in_ticket_view is disabled' do
      it 'saves approval and returns approval action success card when delegatee is not the current user' do
        unstub_context_enhancement_feature
        allow_any_instance_of(Itil::Approval).to receive(:generate_jwt_token).and_return('sample_token')
        ticket = create_ticket({ requester_id: user.id, status: 5 }, create_group(@account, { name: 'Support' }))
        current_approval = create_service_request_approval(approvable: ticket, member_id: @agent.id, delegatee_id: user.id)
        expect(ServiceBot::ExperienceHandler::Msteams::Approval::ApprovalAction.new(params: approval_action_payload(action_id: 'FS_SERVICE_BOT_MSTEAMS_APPROVAL_APPROVE_IN_DM', approval_id: current_approval.id)).call).to eq(expected_update_card_payload(params: { response_type: :approval_action_success_response_payload, approval: current_approval }))
      end

      it 'returns updated approval detail card for change ticket type' do
        unstub_context_enhancement_feature
        allow_any_instance_of(ServiceBot::Services::SaveApprovalAction).to receive(:update_approval).and_return(true)
        current_approval = create_approval_for_itil_change
        allow_any_instance_of(Itil::Approval).to receive(:generate_jwt_token).and_return('sample_token')
        expect(ServiceBot::ExperienceHandler::Msteams::Approval::ApprovalAction.new(params: approval_action_payload(action_id: 'FS_SERVICE_BOT_MSTEAMS_APPROVAL_APPROVE_IN_DM', approval_id: current_approval.id)).call).to eq(expected_update_card_payload(params: { response_type: :approval_action_success_response_change_ticket, approval: current_approval }))
      end

      it 'returns retry message when approval save action fails' do
        unstub_context_enhancement_feature
        current_approval = create_approval_for_helpdesk_ticket
        allow_any_instance_of(ServiceBot::Services::SaveApprovalAction).to receive(:update_approval).and_return(false)
        expect(ServiceBot::ExperienceHandler::Msteams::Approval::ApprovalAction.new(params: approval_action_payload(action_id: 'FS_SERVICE_BOT_MSTEAMS_APPROVAL_APPROVE_IN_DM', approval_id: current_approval.id)).call).to eq(expected_payload(params: { response_type: :save_action_failure_response }))
      end

      it 'saves approval and returns action success card' do
        unstub_context_enhancement_feature
        current_approval = create_approval_for_helpdesk_ticket
        allow_any_instance_of(Itil::Approval).to receive(:generate_jwt_token).and_return('sample_token')
        expect(ServiceBot::ExperienceHandler::Msteams::Approval::ApprovalAction.new(params: approval_action_payload(action_id: 'FS_SERVICE_BOT_MSTEAMS_APPROVAL_APPROVE_IN_DM', approval_id: current_approval.id)).call).to eq(expected_update_card_payload(params: { response_type: :action_success_response_payload, approval: current_approval }))
      end
    end
  end

  context 'when approval is valid' do
    it 'returns updated approval for requester' do
      stub_context_enhancement_feature
      allow_any_instance_of(ServiceBot::Services::SaveApprovalAction).to receive(:update_approval).and_return(true)
      delegate = add_new_user(@account)
      delegate.make_current
      current_approval = create_approval_for_itil_change(delegatee: delegate)
      allow_any_instance_of(Itil::Approval).to receive(:generate_jwt_token).and_return('sample_token')
      expect(ServiceBot::ExperienceHandler::Msteams::Approval::ApprovalAction.new(params: approval_action_payload(action_id: 'FS_SERVICE_BOT_MSTEAMS_APPROVAL_APPROVE_IN_DM', approval_id: current_approval.id)).call).to eq(expected_update_card_payload(params: { response_type: :approval_action_success_response_change_ticket_for_requester, approval: current_approval }))
      unstub_context_enhancement_feature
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
      @change = create_change({ requester_id: @agent.id })
    end

    before(:each) do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).with(any_args).and_return(true)
      allow_any_instance_of(ServiceBot::Msteams::ButtonsHelper).to receive(:show_approval_approval_status?).and_return(true)
      allow_any_instance_of(ServiceBot::Msteams::ButtonsHelper).to receive(:reply_access?).and_return(true)
      allow_any_instance_of(Approval::Record::Base).to receive(:generate_jwt_token).and_return('sample_token')
    end

    it 'calls reject approval form when reject approval does not contain a valid remark' do
      allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::Approval::RejectForm).to receive(:call).and_return('invalid reject remark')
      remark_mandatory_validation_msg = { "description": 'Validation failed', "errors": [ { 'field': 'approval_status', 'message': 'invalid_remark', 'code': 'invalid_value' } ] }
      allow_any_instance_of(::Approval::ApprovalActionService).to receive(:call)
              .and_return(instance_double('Approvals::V1::ResponseHandler', success?: false, response: remark_mandatory_validation_msg ))
      approval = ::Approval::Record::Base.call(response: scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, user_id: user.id, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]}))
      expect(ServiceBot::ExperienceHandler::Msteams::Approval::ApprovalAction.new(params: approval_action_payload(action_id: 'FS_SERVICE_BOT_MSTEAMS_APPROVAL_REJECT_IN_DM', approval_id: approval.id)).call).to eq('invalid reject remark')
    end

    it 'returns retry message when approval save action fails' do
      stub_context_enhancement_feature
      approval = ::Approval::Record::Base.call(response: scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, user_id: user.id, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved]}))
      allow_any_instance_of(::Approval::ApprovalActionService).to receive(:call)
              .and_return(instance_double('Approvals::V1::ResponseHandler', success?: false, response: { code: 'internal_error', message: "We're sorry, but something went wrong" } ))
      mocked_response_hash = private_update_approval_microservice_response(response: private_approval_microservice_base_response(user: @agent))
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      expect(ServiceBot::ExperienceHandler::Msteams::Approval::ApprovalAction.new(params: approval_action_payload(action_id: 'FS_SERVICE_BOT_MSTEAMS_APPROVAL_APPROVE_IN_DM', approval_id: approval.id)).call).to eq(expected_payload(params: { response_type: :save_action_failure_response }))
    end

    it 'returns updated approval for requester when approval is valid' do
      stub_context_enhancement_feature
      delegate = add_new_user(@account)
      delegate.make_current
      approval = ::Approval::Record::Base.call(response: scoped_approvals_microservice_base_response(options: { approvable_id: @change.id, user_id: user.id, approvable_type: 'Itil::Change', approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], remark: "Approved from ms team", delegatee_id: delegate.id}))
      allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::Approval::ApprovalAction).to receive(:approval).and_return(approval)
      mocked_response_hash = private_update_approval_microservice_response(response: private_approval_microservice_base_response(user: @agent))
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      expect(ServiceBot::ExperienceHandler::Msteams::Approval::ApprovalAction.new(params: approval_action_payload(action_id: 'FS_SERVICE_BOT_MSTEAMS_APPROVAL_APPROVE_IN_DM', approval_id: approval.id)).call).to eq(expected_update_card_payload(params: { response_type: :approval_action_success_response_change_ticket_for_requester, approval: approval }))
    end
  end

  private

  def stub_context_enhancement_feature
    allow_any_instance_of(Account).to receive(:context_enhancement_in_ticket_view?).and_return(true)
  end

  def unstub_context_enhancement_feature
    allow_any_instance_of(Account).to receive(:context_enhancement_in_ticket_view?).and_return(false)
  end
end

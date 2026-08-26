# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Ticket::PirApprovalGroupsController, type: :controller, v2_controller: true do
  routes { Ticket::Engine.routes }
  include ApiUsersTestHelper
  include ::Ticket::TicketsTestHelper
  include ControllerTestHelper
  include Itil::ApprovalHelper
  include Itil::ApprovalsV2MicroserviceHelper

  before do
    setup
    stub_public_api
    @agent = add_agent(@account, { user_roles_attributes: [role_id: @account.roles.agent_role.id] }).make_current
    Helpdesk::PostIncidentReportTemplate.where(account_id: @account.id).delete_all
    @account.clear_account_features_cache
    unless @account.features.major_incident?
      Sidekiq::Testing.inline! do
        allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
        @account.features.major_incident.create
      end
    end
    allow(CloudAdapter::Storage).to receive(:store)
    allow(CloudAdapter::Storage).to receive(:read).and_return({ 'msg': '<p>Hello World</p>' }.to_json)
  end

  before(:each) do
    @agent.make_current
    @request.headers['run-as-user'] = @agent.email
    @request.env['HTTP_ACCEPT'] = 'application/json'
  end

  let(:ticket) do
    Current::MajorIncident.mim_event!
    create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
  end
  let(:post_incident_report) { FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id) }
  let(:post_incident_report_template) { FactoryBot.create(:post_incident_report_template, account_id: @account.id, workspace_id: ticket.workspace_id, state: :active) }

  def wrap_cname(params)
    { approval_group: params }
  end

  describe 'Private api cases' do
    def client_type
      ApprovalSets::V2::Private::Client
    end

    def service_name
      :Private
    end

    before(:each) do
      stub_private_api
      @user = add_test_agent
      create_ticket(ticket_type: (TicketConstants::MAJOR_INCIDENT))
      Thread.current[:http_user_agent] = 'test user agent'
    end

    context 'Create approvals cases' do
      def rpc_name
        :CreateApprovalSet
      end

      def create_approval_groups_payload(notified_to = [])
        [
          {
            'name': 'Approval group 1',
            'approval_type': Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone),
            'email_content': 'Email Content',
            'notified_to': notified_to
          }
        ]
      end

      it 'Should render create PIR approval groups response without delegatee information' do
        mocked_response_hash = private_approval_chain_microservice_response(user: @user)
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        req_payload = create_approval_groups_payload([@user.id])
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        post :create, params: construct_params({ ticket_id: ticket.display_id, post_incident_report_id: post_incident_report.display_id , approval_groups: req_payload, version: 'private' })[:params]
        assert_response(200)
      end

      it 'Should throw authorization error for create PIR approval groups w.o privilege' do
        mocked_response_hash = private_approval_chain_microservice_response(user: @user)
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        req_payload = create_approval_groups_payload([@user.id])
        allow_any_instance_of(User).to receive(:privilege?).and_return(false)
        post :create, params: construct_params({ ticket_id: ticket.display_id, post_incident_report_id: post_incident_report.display_id , approval_groups: req_payload, version: 'private' })[:params]
        assert_response(403)
      end

      it 'Should throw authorization error for create PIR approval groups notified w.o privilege' do
        mocked_response_hash = private_approval_chain_microservice_response(user: @user)
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        req_payload = create_approval_groups_payload([@user.id])
        post :create, params: construct_params({ ticket_id: ticket.display_id, post_incident_report_id: post_incident_report.display_id , approval_groups: req_payload, version: 'private' })[:params]
        assert_response(422)
      end
    end

    context 'Cancel approvals cases' do
      def rpc_name
        :CancelApprovalSet
      end

      it 'Should cancel the PIR approval group' do
        mocked_response_hash = private_approval_chain_microservice_response(user: @user, approval_status: 3)
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        allow(@controller).to receive(:verify_ticket_permission).and_return(true)
        allow(@controller).to receive(:allowed_to_access?).and_return(true)
        put :cancel, params: construct_params({ ticket_id: ticket.display_id, post_incident_report_id: post_incident_report.display_id , id: 1, version: 'private' })[:params]
        assert_response(200)
      end
    end

    context 'Update approval group cases' do
      def rpc_name
        :UpdateApprovalSet
      end

      it 'should update name of the existing PIR approval group' do
        mocked_response_hash = private_approval_chain_microservice_response(user: @user)
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        put :update, params: construct_params({ ticket_id: ticket.display_id, post_incident_report_id: post_incident_report.display_id , id: 1, name: Faker::Lorem.sentence , version: 'private' })[:params]
        expect(@controller.send(:notification_type)).to eq(EmailNotification::PIR_APPROVAL)
        assert_response(200)
      end

      it 'Should not update the PIR approval group without privilege' do
        mocked_response_hash = private_approval_chain_microservice_response(user: @user, approval_status: 0)
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        allow(@controller).to receive(:verify_ticket_permission).and_return(true)
        allow(@controller).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        allow(controller).to receive(:can_manage_pir?).and_return(false)
        put :update, params: construct_params({ ticket_id: ticket.display_id, post_incident_report_id: post_incident_report.display_id , id: 1, name: Faker::Lorem.sentence, version: 'private' })[:params]
        assert_response(403)
      end

      it 'Should not update the PIR approval group without user privilege' do
        mocked_response_hash = private_approval_chain_microservice_response(user: @user, approval_status: 0)
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        allow(@controller).to receive(:verify_ticket_permission).and_return(true)
        allow(@controller).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).and_return(false)
        allow(controller).to receive(:can_manage_pir?).and_return(false)
        put :update, params: construct_params({ ticket_id: ticket.display_id, post_incident_report_id: post_incident_report.display_id , id: 1, name: Faker::Lorem.sentence, version: 'private' })[:params]
        assert_response(403)
      end

      it 'Should not update the PIR approval group with privilege' do
        mocked_response_hash = private_approval_chain_microservice_response(user: @user, approval_status: 0)
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        allow(@controller).to receive(:verify_ticket_permission).and_return(true)
        allow(@controller).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        allow(controller).to receive(:can_manage_pir?).and_return(true)
        put :update, params: construct_params({ ticket_id: ticket.display_id, post_incident_report_id: post_incident_report.display_id , id: 1, name: Faker::Lorem.sentence, version: 'private' })[:params]
        assert_response(200)
      end
    end
  end

  describe '#verify_pir_permission' do
    let(:user) { @user || add_test_agent }

    before do
      allow(@controller).to receive(:pir_priv_check_req?).and_return(true)
      allow(@controller).to receive(:can_manage_pir?).and_return(false)
    end

    it 'calls render_request_error when should_throw_error is true' do
      expect(@controller).to receive(:render_request_error).with(:access_denied, 403)
      result = @controller.send(:verify_pir_permission, user, true)
      expect(result).to eq(false)
    end

    it 'does not call render_request_error when should_throw_error is false' do
      expect(@controller).not_to receive(:render_request_error)
      result = @controller.send(:verify_pir_permission, user, false)
      expect(result).to eq(false)
    end
  end
end

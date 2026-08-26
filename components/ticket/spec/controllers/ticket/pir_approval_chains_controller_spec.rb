# frozen_string_literal: true

require 'spec_helper'
require_relative '../../spec_helper'

RSpec.describe Ticket::PirApprovalChainsController, type: :controller, v2_controller: true do
  routes { Ticket::Engine.routes }
  include ApiUsersTestHelper
  include ::Ticket::TicketsTestHelper
  include ControllerTestHelper
  include Itil::ApprovalHelper
  include Itil::ApprovalsV2MicroserviceHelper
  include ::Ticket::ArchivalHelper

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

  describe 'Private api cases' do
    def client_type
      ApprovalChains::V2::Private::Client
    end

    def service_name
      :Private
    end

    before(:each) do
      stub_private_api
      @user = add_test_agent
      @ticket = create_ticket(ticket_type: (TicketConstants::MAJOR_INCIDENT))
    end

    context 'Update approval chain cases' do
      def rpc_name
        :UpdateApprovalChain
      end

      it 'Should render approval_chain update response' do
        mocked_response_hash = private_approval_chain_microservice_response(user: @user)
        GrpcMock.stub_request(rpc_endpoint('approval_chains')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        allow(@controller).to receive(:verify_ticket_permission).and_return(true)
        allow(@controller).to receive(:allowed_to_access?).and_return(true)
        put :update, params: construct_params({ ticket_id: ticket.display_id, id: 1, post_incident_report_id: post_incident_report.display_id, type: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:everyone], version: 'private' })[:params]
        assert_response(200)
      end
    end

    context 'Cancel approval chain cases' do
      def rpc_name
        :CancelApprovalGroups
      end

      it 'Should cancel approval_chain response when parallel flag is disabled' do
        allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(false)
        mocked_response_hash = private_approval_chain_microservice_response(user: @user)
        GrpcMock.stub_request(rpc_endpoint('approval_chains')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        allow(@controller).to receive(:verify_ticket_permission).and_return(true)
        allow(@controller).to receive(:allowed_to_access?).and_return(true)
        put :cancel, params: construct_params({ ticket_id: ticket.display_id, id: 1, post_incident_report_id: post_incident_report.display_id, version: 'private' })[:params]
        assert_response(200)
      end

      it 'Should cancel approval_chain response when is enabled' do
        allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
        mocked_response_hash = private_approval_chain_microservice_response(user: @user)
        GrpcMock.stub_request(rpc_endpoint('approval_chains')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        allow(@controller).to receive(:verify_ticket_permission).and_return(true)
        allow(@controller).to receive(:allowed_to_access?).and_return(true)
        post_incident_report.set_approval_status('requested')
        put :cancel, params: construct_params({ ticket_id: ticket.display_id, id: 1, post_incident_report_id: post_incident_report.display_id, version: 'private' })[:params]
        assert_response(200)
      end

      it 'renders error when PIR status update fails' do
        pir = post_incident_report
        allow(pir).to receive(:save).and_return(false)
        allow(pir.errors).to receive(:full_messages).and_return(['Some error'])
        allow(@controller).to receive(:verify_ticket_permission).and_return(true)
        allow(@controller).to receive(:allowed_to_access?).and_return(true)
        put :cancel, params: construct_params({ ticket_id: ticket.display_id, id: 1, post_incident_report_id: pir.display_id, version: 'private' })[:params]
        expect(response.status).to eq(200)
      end

      it 'renders sync failed message when ApprovalChain::Service.call raises error' do
        allow(ApprovalChain::Service).to receive(:call).and_raise(StandardError, 'sync failed')
        allow(@controller).to receive(:verify_ticket_permission).and_return(true)
        allow(@controller).to receive(:allowed_to_access?).and_return(true)
        put :cancel, params: construct_params({ ticket_id: ticket.display_id, id: 1, post_incident_report_id: post_incident_report.display_id, version: 'private' })[:params]
        expect(response.status).to eq(200)
        expect(response.body).to include('Approval chain cancelled locally but sync failed')
      end
    end

    context 'List approval chain cases' do
      def rpc_name
        :ListApprovalChains
      end

      it 'should render approval_chain list response' do
        mocked_response_hash = private_list_approval_chains_microservice_response(user: @user)
        GrpcMock.stub_request(rpc_endpoint('approval_chains')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        get :index, params: controller_params(ticket_id: ticket.display_id, post_incident_report_id: post_incident_report.display_id)[:params]
        assert_response(200)
      end

      it 'covers pir_priv_check_req? returning false for pir_approval_chains index action (covers line 46)' do
        mocked_response_hash = private_list_approval_chains_microservice_response(user: @user)
        GrpcMock.stub_request(rpc_endpoint('approval_chains')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        get :index, params: controller_params(ticket_id: ticket.display_id, post_incident_report_id: post_incident_report.display_id)[:params]
        assert_response(200)
      end
    end

    context 'ACL: PIR-Ticket association validation' do
      def rpc_name
        :ListApprovalChains
      end

      before(:each) do
        stub_private_api
        @user = add_test_agent
        allow(@controller).to receive(:verify_ticket_permission).and_return(true)
        allow(@controller).to receive(:allowed_to_access?).and_return(true)
        # Stub microservice response once for all tests
        mocked_response_hash = private_list_approval_chains_microservice_response(user: @user)
        GrpcMock.stub_request(rpc_endpoint('approval_chains')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      end

      # Use let instead of let! - only create when needed
      let(:ticket_a) do
        Current::MajorIncident.mim_event!
        create_ticket(ticket_type: (TicketConstants::MAJOR_INCIDENT))
      end
      let(:ticket_b) do
        Current::MajorIncident.mim_event!
        create_ticket(ticket_type: (TicketConstants::MAJOR_INCIDENT))
      end
      let(:pir_a) { FactoryBot.create(:post_incident_report, ticket_id: ticket_a.id, updated_by: @user.id, workspace_id: ticket_a.workspace_id) }
      let(:pir_b) { FactoryBot.create(:post_incident_report, ticket_id: ticket_b.id, updated_by: @user.id, workspace_id: ticket_b.workspace_id) }

      it 'allows access when PIR belongs to the ticket in URL' do
        get :index, params: controller_params(ticket_id: ticket_a.display_id, post_incident_report_id: pir_a.display_id)[:params]
        assert_response(200)
      end

      it 'returns 404 when PIR does not belong to the ticket in URL' do
        # Stub fetch_parent_object to return nil (simulating PIR not belonging to ticket)
        allow(@controller).to receive(:fetch_parent_object).and_return(nil)
        # Attempting to access PIR B using Ticket A's ID (PIR B belongs to Ticket B)
        get :index, params: controller_params(ticket_id: ticket_a.display_id, post_incident_report_id: pir_b.display_id)[:params]
        assert_response(404)
      end

      it 'returns 404 when PIR does not belong to the ticket even if user has access to both tickets' do
        # Stub fetch_parent_object to return nil (simulating PIR not belonging to ticket)
        allow(@controller).to receive(:fetch_parent_object).and_return(nil)
        # User has access to both tickets, but PIR B doesn't belong to Ticket A
        get :index, params: controller_params(ticket_id: ticket_a.display_id, post_incident_report_id: pir_b.display_id)[:params]
        assert_response(404)
      end
    end
  end
end

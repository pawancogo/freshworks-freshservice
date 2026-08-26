# frozen_string_literal: true

require 'spec_helper'
require_relative '../../spec_helper'

RSpec.describe Ticket::TicketApprovalChainsController, type: :controller, v2_controller: true do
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
  end

  before(:each) do
    @agent.make_current
    @request.headers['run-as-user'] = @agent.email
    @request.env['HTTP_ACCEPT'] = 'application/json'
  end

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
      @ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
    end

    context 'Update approval chain cases' do
      def rpc_name
        :UpdateApprovalChain
      end

      it 'Should render approval_chain update response', testID: '61735913' do
        mocked_response_hash = private_approval_chain_microservice_response(user: @user)
        GrpcMock.stub_request(rpc_endpoint('approval_chains')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        allow(@controller).to receive(:verify_ticket_permission).and_return(true)
        allow(@controller).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
        put :update, params: construct_params({ ticket_id: @ticket.display_id, id: 1, type: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:everyone], version: 'private' })[:params]
        assert_response(200)
        validate_json_schema(:private_update_approval_chain, JSON.parse(response.body))
      end

      it "Should throw error when 'type' param is not present" do
        allow(@controller).to receive(:verify_ticket_permission).and_return(true)
        allow(@controller).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
        put :update, params: construct_params({ ticket_id: @ticket.display_id, id: 1, version: 'private' })[:params]
        assert_response(400)
      end

      it 'Should throw error when ticket is not present' do
        allow(@controller).to receive(:verify_ticket_permission).and_return(true)
        allow(@controller).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
        put :update, params: construct_params({ ticket_id: Faker::Number.number(digits: 3).to_i, id: 1, type: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:everyone], version: 'private' })[:params]
        assert_response(404)
      end

      it 'Should throw access_denied when user does not have ticket permission' do
        allow(@controller).to receive(:verify_ticket_permission).and_return(false)
        allow(@controller).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
        put :update, params: construct_params({ ticket_id: @ticket.display_id, id: 1, type: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:everyone], version: 'private' })[:params]
        assert_response(403)
        expect(parsed_response['code']).to eql('access_denied')
      end

      it 'when approval service call fails' do
        error = GRPC::BadStatus.new(GRPC::Core::StatusCodes::NOT_FOUND, 'Account not found', { 'error_attribute' => 'Account not found' })
        GrpcMock.stub_request(rpc_endpoint('approval_chains')).to_raise(error)
        allow(@controller).to receive(:verify_ticket_permission).and_return(false)
        allow(@controller).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
        put :update, params: construct_params({ ticket_id: @ticket.display_id, id: 1, type: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:everyone], version: 'private' })[:params]
        assert_response(403)
      end

      it 'when result from service has error' do
        allow_any_instance_of(ApprovalChain::Handlers::UpdateApprovalChainHandler).to receive(:call).and_return(double('Result', success?: false, response: {}, code: 500))
        allow(@controller).to receive(:verify_ticket_permission).and_return(true)
        allow(@controller).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
        expect_any_instance_of(ApprovalChain::Transformers::ResponseTransformer).not_to receive(:call)
        put :update, params: construct_params({ ticket_id: @ticket.display_id, id: 1, type: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:everyone], version: 'private' })[:params]
        assert_response(500)
      end

      it 'should throw validation on archived ticket' do
        archived_ticket = instance_double(Helpdesk::ArchivedDB::Ticket)
        allow(archived_ticket).to receive(:is_a?) do |klass|
          klass == Helpdesk::ArchivedDB::Ticket
        end
        allow(@controller).to receive(:verify_ticket_permission).and_return(true)
        allow_any_instance_of(Ticket::TicketApprovalControllerConcern).to receive(:fetch_parent_object).and_return(archived_ticket)
        # allow(archived_ticket).to receive(:is_a?).with(Helpdesk::ArchivedDB::Ticket).and_return(true)
        put :update, params: construct_params({ ticket_id: @ticket.display_id, id: 1, type: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:everyone], version: 'private' })[:params]
        assert_response(400)
        expect(parsed_response['errors'][0]['message']).to eql("You can't perform this action on an archived ticket")
      end
    end

    context 'List approval chain cases' do

      def rpc_name
        :ListApprovalChains
      end

      it 'should render approval_chain list response' do
        mocked_response_hash = private_list_approval_chains_microservice_response(user: @user)
        GrpcMock.stub_request(rpc_endpoint('approval_chains')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
        get :index, params: controller_params(ticket_id: @ticket.display_id)[:params]
        assert_response(200)
        validate_json_schema(:private_list_approval_chains, JSON.parse(response.body))
      end

      it 'should render approval_chain list response with delegatee info in approval remarks' do
        mocked_response_hash = private_list_approval_chains_microservice_response(user: @user)
        mocked_response_hash[:approval_chains][0][:approval_groups][0][:approvals][0][:remark] = [
          { 'status' => 1, 'data' => 'approved', 'updated_at' => Time.now.utc.iso8601, 'delegate_id' => @user.id }
        ]
        GrpcMock.stub_request(rpc_endpoint('approval_chains')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
        get :index, params: controller_params(ticket_id: @ticket.display_id)[:params]
        assert_response(200)
        result = JSON.parse(response.body)
        expect(result['approval_chains'][0]['approval_groups'][0]['approvals'][0]['remark'][0]['delegatee']).to_not be_nil
        expect(result['approval_chains'][0]['approval_groups'][0]['approvals'][0]['remark'][0]['delegatee']['name']).to eq(@user.name)
      end

      it 'should render approval_chain list response without delegatee info in approval remarks' do
        mocked_response_hash = private_list_approval_chains_microservice_response(user: @user)
        mocked_response_hash[:approval_chains][0][:approval_groups][0][:approvals][0][:remark] = [
          { 'status' => 1, 'data' => 'approved', 'updated_at' => Time.now.utc.iso8601 }
        ]
        GrpcMock.stub_request(rpc_endpoint('approval_chains')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
        get :index, params: controller_params(ticket_id: @ticket.display_id)[:params]
        assert_response(200)
        result = JSON.parse(response.body)
        expect(result['approval_chains'][0]['approval_groups'][0]['approvals'][0]['remark'][0]['delegatee']).to be_nil
      end

      it 'should render approval_chain list response without delegatee info in approval remarks if delegatee id in invalid' do
        mocked_response_hash = private_list_approval_chains_microservice_response(user: @user)
        mocked_response_hash[:approval_chains][0][:approval_groups][0][:approvals][0][:remark] = [
          { 'status' => 1, 'data' => 'approved', 'updated_at' => Time.now.utc.iso8601, 'delegate_id' => Faker::Number.number(digits: 5).to_i }
        ]
        GrpcMock.stub_request(rpc_endpoint('approval_chains')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
        get :index, params: controller_params(ticket_id: @ticket.display_id)[:params]
        assert_response(200)
        result = JSON.parse(response.body)
        expect(result['approval_chains'][0]['approval_groups'][0]['approvals'][0]['remark'][0]['delegatee']).to be_nil
      end

      it 'should render approval_chain list response for archived ticket' do
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        stub_archived_lego_record(ticket.id)
        mocked_response_hash = private_list_approval_chains_microservice_response(user: @user)
        GrpcMock.stub_request(rpc_endpoint('approval_chains')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
        get :index, params: controller_params(ticket_id: ticket.display_id)[:params]
        assert_response(200)
        validate_json_schema(:private_list_approval_chains, JSON.parse(response.body))
      end

      it 'should render approval_chain list response without error when group has user_id that does not match approvals' do
        mocked_response_hash = private_list_approval_chains_microservice_response(user: @user)
        mocked_response_hash[:approval_chains][0][:approval_groups][0][:user_id] = add_test_agent.id
        GrpcMock.stub_request(rpc_endpoint('approval_chains')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
        get :index, params: controller_params(ticket_id: @ticket.display_id)[:params]
        assert_response(200)
      end

      it 'should render approval_chain list on mobile_request for requester', testID: '61731809' do
        allow(@controller).to receive(:is_native_mobile?).and_return(true)
        mocked_response_hash = private_list_approval_chains_microservice_response(user: @user)
        GrpcMock.stub_request(rpc_endpoint('approval_chains')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
        get :index, params: controller_params(ticket_id: @ticket.display_id)[:params]
        assert_response(200)
        validate_json_schema(:private_list_approval_chains, JSON.parse(response.body))
      end

      it 'should throw validation when the request is not from mobile and current user has no verify_ticket_permission' do
        allow(@controller).to receive(:verify_ticket_permission).and_return(false)
        get :index, params: controller_params(ticket_id: @ticket.display_id)[:params]
        assert_response(403)
      end

      it 'should throw validation when request is from mobile and current user has no approval in latest chain' do
        allow(@controller).to receive(:is_native_mobile?).and_return(true)
        user_access_validation_msg = { 'description': 'Validation failed', 'errors': [ { 'field': 'user', 'message': "User doesn't have access to viewing the approvals for the given approvable" } ] }
        allow_any_instance_of(::ApprovalChain::Service).to receive(:call)
              .and_return(instance_double('ApprovalChain::V2::ResponseHandler', success?: false, response: user_access_validation_msg, code: 403 ))
        get :index, params: controller_params(ticket_id: @ticket.display_id)[:params]
        expect(response.status).to eq(403)
        result = JSON.parse(response.body)
        expect(result['errors'][0]['message']).to eq("User doesn't have access to viewing the approvals for the given approvable")
      end
    end
  end

  describe 'Public api cases' do
    def client_type
      ApprovalChains::V2::Public::Client
    end

    def service_name
      :Public
    end

    before(:each) do
      stub_public_api
      @user = add_test_agent
      @ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
    end

    context 'Update approval chain cases' do
      def rpc_name
        :UpdateApprovalChain
      end

      it 'Should render approval_chain update response' do
        mocked_response_hash = public_update_approval_chain_microservice_response
        GrpcMock.stub_request(rpc_endpoint('approval_chains')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        allow(@controller).to receive(:verify_ticket_permission).and_return(true)
        allow(@controller).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
        put :update, params: construct_params({ ticket_id: @ticket.display_id, rule: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:anyone], version: 'public' })[:params]
        assert_response(200)
        validate_json_schema(:public_update_approval_chain, JSON.parse(response.body))
      end

      it "Should throw error when 'rule' param is not present" do
        allow(@controller).to receive(:verify_ticket_permission).and_return(true)
        allow(@controller).to receive(:allowed_to_access?).and_return(true)
        put :update, params: construct_params({ ticket_id: @ticket.display_id, version: 'public' })[:params]
        assert_response(400)
      end

      it 'should throw validation for invalid rule type' do
        put :update, params: construct_params({ ticket_id: @ticket.display_id, rule: 100, version: 'public' })[:params]
        assert_response(400)
        expect(parsed_response['errors'][0]['message']).to eql("It should be one of these values: '1,2,3,4'")
        expect(parsed_response['errors'][0]['field']).to eql('rule')
      end

      it 'Should throw error when ticket is not present' do
        allow(@controller).to receive(:verify_ticket_permission).and_return(true)
        allow(@controller).to receive(:allowed_to_access?).and_return(true)
        put :update, params: construct_params({ ticket_id: Faker::Number.number(digits: 3).to_i, rule: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:everyone], version: 'public' })[:params]
        assert_response(404)
      end

      it 'Should throw access_denied when user does not have ticket permission' do
        allow(@controller).to receive(:verify_ticket_permission).and_return(false)
        allow(@controller).to receive(:allowed_to_access?).and_return(true)
        put :update, params: construct_params({ ticket_id: @ticket.display_id, rule: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:everyone], version: 'public' })[:params]
        assert_response(403)
        expect(parsed_response['code']).to eql('access_denied')
      end

      it 'when approval service call fails' do
        error = GRPC::BadStatus.new(GRPC::Core::StatusCodes::NOT_FOUND, 'Account not found', { 'error_attribute' => 'Account not found' })
        GrpcMock.stub_request(rpc_endpoint('approval_chains')).to_raise(error)
        allow(@controller).to receive(:verify_ticket_permission).and_return(false)
        allow(@controller).to receive(:allowed_to_access?).and_return(true)
        put :update, params: construct_params({ ticket_id: @ticket.display_id, rule: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:everyone], version: 'public' })[:params]
        assert_response(403)
      end

      it 'should throw validation on archived ticket' do
        archived_ticket = instance_double(Helpdesk::ArchivedDB::Ticket)
        allow_any_instance_of(Ticket::TicketApprovalControllerConcern).to receive(:fetch_parent_object).and_return(archived_ticket)
        allow(@controller).to receive(:verify_ticket_permission).and_return(true)
        # allow(archived_ticket).to receive(:is_a?).with(Helpdesk::ArchivedDB::Ticket).and_return(true)
        allow(archived_ticket).to receive(:is_a?) do |klass|
          klass == Helpdesk::ArchivedDB::Ticket
        end
        put :update, params: construct_params({ ticket_id: @ticket.display_id, rule: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:everyone], version: 'public' })[:params]
        assert_response(400)
        expect(parsed_response['errors'][0]['message']).to eql("You can't perform this action on an archived ticket")
      end

      it 'Should throw error when ticket is soft deleted' do
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        ticket.deleted = true
        ticket.save!
        put :update, params: construct_params({ ticket_id: ticket.display_id, rule: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:everyone], version: 'public' })[:params]
        assert_response(400)
        expect(parsed_response['errors'][0]['message']).to eql("You can't perform this action on a deleted ticket")
      end
    end
  end
end

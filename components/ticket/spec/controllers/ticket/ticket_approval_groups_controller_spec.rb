# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Ticket::TicketApprovalGroupsController, type: :controller, v2_controller: true do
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
  end

  before(:each) do
    @agent.make_current
    @request.headers['run-as-user'] = @agent.email
    @request.env['HTTP_ACCEPT'] = 'application/json'
  end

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
      @ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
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

      it 'Should render create ticket approval groups response without delegatee information' do
        mocked_response_hash = private_approval_chain_microservice_response(user: @user)
        allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        req_payload = create_approval_groups_payload([@user.id])
        post :create, params: construct_params({ ticket_id: @ticket.display_id, approval_groups: req_payload, version: 'private' })[:params]
        assert_response(200)
        validate_json_schema(:private_create_approval_groups, JSON.parse(response.body))
      end

      it 'Should render create ticket approval response with delegatee information' do
        delegatee_user = add_test_agent
        mocked_response_hash = private_approval_chain_microservice_response(user: @user)
        allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
        mocked_response_hash[:approval_chain][:approval_groups][0][:approvals][0][:delegatee_id] = delegatee_user.id
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        req_payload = create_approval_groups_payload([@user.id])
        post :create, params: construct_params({ ticket_id: @ticket.display_id, approval_groups: req_payload, version: 'private' })[:params]
        assert_response(200)
        validate_json_schema(:private_create_approval_groups, JSON.parse(response.body))
      end

      it 'Should create approval failure case' do
        mocked_response_hash = private_approval_chain_microservice_response(user: @user)
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        grpc_response = GrpcHelper.render_as_grpc_object({ }, client_output_class)
        allow(grpc_response).to receive(:success?).and_return(false)
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(grpc_response)
        req_payload = create_approval_groups_payload([@user.id])
        post :create, params: construct_params({ ticket_id: @ticket.display_id, approval_groups: req_payload, version: 'private' })[:params]
        assert_response(500)
      end

      it "Should throw error when 'notified_to' user is not present" do
        req_payload = create_approval_groups_payload([Faker::Number.number(digits: 3).to_i])
        post :create, params: construct_params({ ticket_id: @ticket.display_id, approval_groups: req_payload, version: 'private' })[:params]
        assert_response(400)
        expect(parsed_response['errors'][0]['message']).to eql('One or more approvers not present')
      end

      it 'Should throw error when ticket is soft deleted' do
        req_payload = create_approval_groups_payload([@user.id])
        ticket1 = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        ticket1.deleted = true
        ticket1.save!
        post :create, params: construct_params({ ticket_id: ticket1.display_id, approval_groups: req_payload, version: 'private' })[:params]
        assert_response(400)
        expect(parsed_response['errors'][0]['message']).to eql("You can't perform this action on a deleted ticket")
      end

      it 'Should throw error when ticket is closed' do
        req_payload = create_approval_groups_payload([@user.id])
        ticket1 = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        ticket1.status = ::Ticket::TicketField::TicketStatus::CLOSED
        ticket1.save!
        post :create, params: construct_params({ ticket_id: ticket1.display_id, approval_groups: req_payload, version: 'private' })[:params]
        assert_response(400)
        expect(parsed_response['errors'][0]['message']).to eql("You can't perform this action on a resolved/closed ticket")
      end

      it 'Should throw error when ticket is not present' do
        req_payload = create_approval_groups_payload([@user.id])
        post :create, params: construct_params({ ticket_id: Faker::Number.number(digits: 3).to_i, approval_groups: req_payload, version: 'private' })[:params]
        assert_response(404)
      end

      it 'Should throw error when self approval is blocked' do
        allow(User).to receive(:current).and_return(@user)
        allow_any_instance_of(User).to receive(:admin_tasks).and_return(false)
        allow_any_instance_of(Account).to receive(:block_self_approvals?).and_return(true)
        req_payload = create_approval_groups_payload([@user.id])
        post :create, params: construct_params({ ticket_id: @ticket.display_id, approval_groups: req_payload, version: 'private' })[:params]
        assert_response(400)
        expect(parsed_response['errors'][0]['code']).to eql('invalid_value')
        expect(parsed_response['errors'][0]['field']).to eql('notified_to')
        expect(parsed_response['errors'][0]['message']).to eql('Approvers List Empty/Self Approvals Blocked')
      end

      it "Should throw error when 'notified_to' params is missing" do
        req_payload = create_approval_groups_payload
        req_payload[0].delete(:notified_to)
        post :create, params: construct_params({ ticket_id: @ticket.display_id, approval_groups: req_payload, version: 'private' })[:params]
        assert_response(400)
        expect(parsed_response['errors'][0]['code']).to eql('missing_field')
        expect(parsed_response['errors'][0]['field']).to eql('notified_to')
      end

      it "Should throw error when 'notified_to' params is empty" do
        req_payload = create_approval_groups_payload
        post :create, params: construct_params({ ticket_id: @ticket.display_id, approval_groups: req_payload, version: 'private' })[:params]
        assert_response(400)
        expect(parsed_response['errors'][0]['code']).to eql('invalid_value')
        expect(parsed_response['errors'][0]['field']).to eql('notified_to')
      end

      it 'Should throw access_denied when user does not have ticket permission' do
        allow(@controller).to receive(:verify_ticket_permission).and_return(false)
        allow(@controller).to receive(:allowed_to_access?).and_return(true)
        req_payload = create_approval_groups_payload([@user.id])
        post :create, params: construct_params({ ticket_id: @ticket.display_id, approval_groups: req_payload, version: 'private' })[:params]
        assert_response(403)
        expect(parsed_response['code']).to eql('access_denied')
      end
    end

    context 'Cancel approvals cases' do
      def rpc_name
        :CancelApprovalSet
      end

      it 'Should cancel the approval group', testID: '61735894' do
        mocked_response_hash = private_approval_chain_microservice_response(user: @user, approval_status: 3)
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        allow(@controller).to receive(:verify_ticket_permission).and_return(true)
        allow(@controller).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
        put :cancel, params: construct_params({ ticket_id: @ticket.display_id, id: 1, version: 'private' })[:params]
        assert_response(200)
      end
    end

    context 'Update approval group cases' do
      def rpc_name
        :UpdateApprovalSet
      end

      it 'should update name of the existing approval group' do
        mocked_response_hash = private_approval_chain_microservice_response(user: @user)
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        put :update, params: construct_params({ ticket_id: @ticket.display_id, id: 1, name: Faker::Lorem.sentence , version: 'private' })[:params]
        assert_response(200)
      end

      it 'should add approvers to approval group' do
        mocked_response_hash = private_approval_chain_microservice_response(user: @user)
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        put :update, params: construct_params({ ticket_id: @ticket.display_id, id: 1, notified_to: [@user.id], email_content: Faker::Lorem.sentence, version: 'private' })[:params]
        assert_response(200)
      end

      it 'should update approval type of the approval group' do
        mocked_response_hash = private_approval_chain_microservice_response(user: @user)
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        put :update, params: construct_params({ ticket_id: @ticket.display_id, id: 1, approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone),  version: 'private' })[:params]
        assert_response(200)
      end

      it 'should add other approvers when block_self_approvals flag is enabled' do
        approver = add_test_agent
        allow(User).to receive(:current).and_return(@user)
        allow_any_instance_of(Account).to receive(:block_self_approvals?).and_return(true)
        mocked_response_hash = private_approval_chain_microservice_response(user: approver)
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        put :update, params: construct_params({ ticket_id: @ticket.display_id, id: 1, notified_to: [approver.id], email_content: Faker::Lorem.sentence, version: 'private' })[:params]
        assert_response(200)
      end

      it 'should throw error for invaid ticket' do
        invalid_id = @account.tickets.last.id + 1
        put :update, params: construct_params({ ticket_id: invalid_id, id: 1, name: Faker::Lorem.sentence , version: 'private' })[:params]
        assert_response(404)
      end

      it 'Should throw error when ticket is closed' do
        ticket1 = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        ticket1.status = ::Ticket::TicketField::TicketStatus::CLOSED
        ticket1.save!
        post :create, params: construct_params({ ticket_id: ticket1.display_id, name: Faker::Lorem.sentence , version: 'private' })[:params]
        assert_response(400)
        expect(parsed_response['errors'][0]['message']).to eql("You can't perform this action on a resolved/closed ticket")
      end

      it 'should throw error when approval status is udpated' do
        put :update, params: construct_params({ ticket_id: @ticket.display_id, id: 1, approval_status: 3, version: 'private' })[:params]
        assert_response(400)
        expect(parsed_response['errors'][0]['code']).to eql('invalid_field')
        expect(parsed_response['errors'][0]['field']).to eql('approval_status')
      end

      it 'should throw error when self approval is blocked' do
        allow(User).to receive(:current).and_return(@user)
        allow_any_instance_of(User).to receive(:admin_tasks).and_return(false)
        allow_any_instance_of(Account).to receive(:block_self_approvals?).and_return(true)
        put :update, params: construct_params({ ticket_id: @ticket.display_id, id: 1, notified_to: [@user.id], email_content: Faker::Lorem.sentence, version: 'private' })[:params]
        assert_response(400)
        expect(parsed_response['errors'][0]['code']).to eql('invalid_value')
        expect(parsed_response['errors'][0]['field']).to eql('notified_to')
        expect(parsed_response['errors'][0]['message']).to eql('Approvers List Empty/Self Approvals Blocked')
      end

      it 'Should throw access_denied when edit_ticket_approval_groups privilege is not present', testID: '6173908' do
        custom_role_without_privilege = create_role({ name: 'restricted edit_ticket_approval_groups role', privilege_list: @user.abilities - [:edit_ticket_approval_groups] } )
        restricted_user = add_agent(@account, { role_ids: ["#{custom_role_without_privilege.id}"], privileges: custom_role_without_privilege.privileges })
        allow(@controller).to receive(:api_current_user).and_return(restricted_user)
        post :create, params: construct_params({ ticket_id: @ticket.display_id, name: Faker::Lorem.sentence , version: 'private' })[:params]
        assert_response(403)
      end
    end

    context 'Bulk update approval group cases' do
      def rpc_name
        :BulkUpdateApprovalsSet
      end

      let(:params) do
        {
          filter_attributes: { id: [1, 2] },
          values_to_update: { wf_event_id: 5, wf_jid: '3' }
        }
      end

      it 'calls the handler via service and returns successful result' do
        mocked_response_hash = multi_status_response(response: true)
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        result = ApprovalGroup::Service.call(params: params, action: :bulk_update_approvals_set)
        expect(result.response).to eq({ success: true })
      end
    end
  end

  describe 'Public api cases' do
    def client_type
      ApprovalSets::V2::Public::Client
    end

    def service_name
      :Public
    end

    before(:each) do
      stub_public_api
      @user = add_test_agent
      @ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
    end

    context 'List approval groups' do

      def rpc_name
        :ListApprovalSets
      end

      it 'should render approval_group list response' do
        mocked_response_hash = public_list_approval_groups_response
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        get :index, params: controller_params(ticket_id: @ticket.display_id, version: 'public')[:params]
        assert_response(200)
        validate_json_schema(:public_list_approval_groups, JSON.parse(response.body))
      end
    end

    context 'Cancel approval group' do

      def rpc_name
        :UpdateApprovalSet
      end

      it 'should cancel the approval group' do
        mocked_response_hash = public_approval_groups_microservice_response
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        put :update, params: construct_params({ ticket_id: @ticket.display_id, id: 1, approval_status: 3,  version: 'public' })[:params]
        assert_response(200)
      end

      it 'should return access_denied on cancelling the approval group without privilege', testID: %w(61735897 61735911) do
        allow(@controller).to receive(:cancel_permission?).and_return(false)
        put :update, params: construct_params({ ticket_id: @ticket.display_id, id: 1, approval_status: 3,  version: 'public' })[:params]
        assert_response(403)
      end

      it 'should throw validation when approval_status is updated along with other fields' do
        put :update, params: construct_params({ ticket_id: @ticket.display_id, id: 1, approval_status: 3, name: Faker::Lorem.sentence, version: 'public' })[:params]
        assert_response(400)
        expect(parsed_response['errors'][0]['code']).to eql('invalid_value')
        expect(parsed_response['errors'][0]['field']).to eql('approval_status')
        expect(parsed_response['errors'][0]['message']).to eql('Approval group status cannot be updated along with other attributes')
      end

      it 'should throw validation when invalid status value is updated' do
        put :update, params: construct_params({ ticket_id: @ticket.display_id, id: 1, approval_status: 1, version: 'public' })[:params]
        assert_response(400)
        expect(parsed_response['errors'][0]['code']).to eql('invalid_value')
        expect(parsed_response['errors'][0]['field']).to eql('approval_status')
        expect(parsed_response['errors'][0]['message']).to eql("It should be one of these values: '3'")
      end
    end

    context 'Update approval group' do

      def rpc_name
        :UpdateApprovalSet
      end

      it 'should update name of the existing approval group' do
        mocked_response_hash = public_approval_groups_microservice_response
        mocked_response_hash[:approval_group][:approvals] = [mocked_response_hash[:approval_group][:approvals].first.except(:approval_type, :level_id)]
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        put :update, params: construct_params({ ticket_id: @ticket.display_id, id: 1, name: Faker::Lorem.sentence,  version: 'public' })[:params]
        assert_response(200)
      end

      it 'should add approvers to approval group' do
        approver = add_test_agent
        mocked_response_hash = public_approval_groups_microservice_response
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        put :update, params: construct_params({ ticket_id: @ticket.display_id, id: 1, approver_ids: [approver.id], email_content: Faker::Lorem.sentence,  version: 'public' })[:params]
        assert_response(200)
      end

      it 'should add approvers to approval group without email_content' do
        mocked_response_hash = public_approval_groups_microservice_response
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        put :update, params: construct_params({ ticket_id: @ticket.display_id, id: 1, approver_ids: [@agent.id], version: 'public' })[:params]
        assert_response(200)
      end

      it 'should add approvers with delegatee to approval group' do
        delegatee_user = add_test_agent
        mocked_response_hash = public_approval_groups_microservice_response
        mocked_response_hash[:approval_group][:approvals][0][:delegatee_id] = delegatee_user.id
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        put :update, params: construct_params({ ticket_id: @ticket.display_id, id: 1, approver_ids: [@user.id], email_content: Faker::Lorem.sentence,  version: 'public' })[:params]
        assert_response(200)
      end

      it 'should update approval type of the approval group' do
        mocked_response_hash = public_approval_groups_microservice_response
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        put :update, params: construct_params({ ticket_id: @ticket.display_id, id: 1, approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone),  version: 'public' })[:params]
        assert_response(200)
      end

      it 'should throw validation for invalid approval type' do
        put :update, params: construct_params({ ticket_id: @ticket.display_id, id: 1, approval_type: 10,  version: 'public' })[:params]
        assert_response(400)
      end

      it 'should throw error for invaid ticket' do
        put :update, params: construct_params({ ticket_id: @account.tickets.last.id + 1, id: 1, name: Faker::Lorem.sentence , version: 'public' })[:params]
        assert_response(404)
      end

      it 'Should throw error when ticket is closed' do
        ticket1 = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        ticket1.status = ::Ticket::TicketField::TicketStatus::CLOSED
        ticket1.save!
        post :update, params: construct_params({ ticket_id: ticket1.display_id, id: 1, name: Faker::Lorem.sentence , version: 'public' })[:params]
        assert_response(400)
        expect(parsed_response['errors'][0]['message']).to eql("You can't perform this action on a resolved/closed ticket")
      end

      it 'should throw error when self approval is blocked' do
        allow(User).to receive(:current).and_return(@user)
        allow_any_instance_of(User).to receive(:admin_tasks).and_return(false)
        allow_any_instance_of(Account).to receive(:block_self_approvals?).and_return(true)
        put :update, params: construct_params({ ticket_id: @ticket.display_id, id: 1, approver_ids: [@user.id] , version: 'public' })[:params]
        assert_response(400)
        expect(parsed_response['errors'][0]['code']).to eql('invalid_value')
        expect(parsed_response['errors'][0]['field']).to eql('approver_ids')
        expect(parsed_response['errors'][0]['message']).to eql('Approvers List Empty/Self Approvals Blocked')
      end
    end

    context 'create approval group' do

      def rpc_name
        :CreateApprovalSet
      end

      it 'should create approval group', testID: '61735907' do
        approver = add_test_agent
        mocked_response_hash = public_approval_groups_microservice_response
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        post :create, params: construct_params({ ticket_id: @ticket.display_id, name: Faker::Lorem.sentence, approver_ids: [approver.id], approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone), email_content: 'Test mail content', version: 'public' })[:params]
        assert_response(200)
      end

      it 'should create approval group when email_content is not passed' do
        approver = add_test_agent
        mocked_response_hash = public_approval_groups_microservice_response
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        post :create, params: construct_params({ ticket_id: @ticket.display_id, name: Faker::Lorem.sentence, approver_ids: [approver.id], approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone), version: 'public' })[:params]
        assert_response(200)
      end

      it 'should throw error when approval_type is not present' do
        post :create, params: construct_params({ ticket_id: @ticket.display_id, name: Faker::Lorem.sentence, approver_ids: [@agent.id], version: 'public' })[:params]
        assert_response(400)
      end

      it 'should throw error when approver_ids is not present' do
        post :create, params: construct_params({ ticket_id: @ticket.display_id, name: Faker::Lorem.sentence, approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone), version: 'public' })[:params]
        assert_response(400)
      end

      it 'should throw error when name is not present' do
        post :create, params: construct_params({ ticket_id: @ticket.display_id, approver_ids: [@agent.id], approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone), version: 'public' })[:params]
        assert_response(400)
      end

      it 'should throw error for invaid ticket' do
        post :create, params: construct_params({ ticket_id: @account.tickets.last.id + 1, name: Faker::Lorem.sentence, approver_ids: [@user.id], approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone), version: 'public' })[:params]
        assert_response(404)
      end

      it 'should throw error when self approval is blocked' do
        allow(User).to receive(:current).and_return(@user)
        allow_any_instance_of(User).to receive(:admin_tasks).and_return(false)
        allow_any_instance_of(Account).to receive(:block_self_approvals?).and_return(true)
        post :create, params: construct_params({ ticket_id: @ticket.display_id, name: Faker::Lorem.sentence, approver_ids: [@user.id], approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone), version: 'public' })[:params]
        assert_response(400)
        expect(parsed_response['errors'][0]['code']).to eql('invalid_value')
        expect(parsed_response['errors'][0]['field']).to eql('approver_ids')
        expect(parsed_response['errors'][0]['message']).to eql('Approvers List Empty/Self Approvals Blocked')
      end
    end
  end
end

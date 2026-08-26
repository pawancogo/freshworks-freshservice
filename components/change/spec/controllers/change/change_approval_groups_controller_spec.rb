# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Change::ChangeApprovalGroupsController, type: :controller, v2_controller: true do
  routes { Change::Engine.routes }
  include ApiUsersTestHelper
  include Itil::ChangeHelper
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
      @change = create_change
    end

    context 'Create approvals cases' do
      def rpc_name
        :CreateApprovalSet
      end

      def create_approval_groups_payload(user_id)
        [
          {
            'name': 'Approval group 1',
            'approval_type': Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone),
            'email_content': 'Email Content',
            'notified_to': [
              user_id
            ]
          }
        ]
      end

      it 'Should render create change approval groups response' do
        mocked_response_hash = private_approval_chain_microservice_response(user: @user)
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        allow_any_instance_of(User).to receive(:has_change_permission?).and_return(true)
        allow(@controller).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
        req_payload = create_approval_groups_payload(@user.id)
        post :create, params: construct_params({ change_id: @change.display_id, approval_groups: req_payload, version: 'private' })[:params]
        assert_response(200)
        validate_json_schema(:private_create_approval_groups, JSON.parse(response.body))
      end

      it 'Should throw access_denied when user does not have change permission' do
        mocked_response_hash = private_approval_chain_microservice_response(user: @user)
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        allow_any_instance_of(User).to receive(:has_change_permission?).and_return(false)
        allow(@controller).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
        req_payload = create_approval_groups_payload(@user.id)
        post :create, params: construct_params({ change_id: @change.display_id, approval_groups: req_payload, version: 'private' })[:params]
        assert_response(403)
      end

      it 'Should throw error when change is not present' do
        mocked_response_hash = private_approval_chain_microservice_response(user: @user)
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        allow(@controller).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
        req_payload = create_approval_groups_payload(@user.id)
        post :create, params: construct_params({ change_id: Faker::Number.number(digits: 3).to_i, approval_groups: req_payload, version: 'private' })[:params]
        assert_response(404)
        validate_json_schema(:private_create_approval_groups, JSON.parse(response.body))
      end

      it 'Should enqueue email notification worker when change owner is present' do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          mocked_response_hash = private_approval_chain_microservice_response(user: @user)
          GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
          allow_any_instance_of(User).to receive(:has_change_permission?).and_return(true)
          allow(@controller).to receive(:allowed_to_access?).and_return(true)
          allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
          req_payload = create_approval_groups_payload(@user.id)
          change = create_change
          change.owner_id = @user.id
          change.save!
          post :create, params: construct_params({ change_id: change.display_id, approval_groups: req_payload, version: 'private' })[:params]
          assert_response(200)
          validate_json_schema(:private_create_approval_groups, JSON.parse(response.body))
          queue_name = LoadBalancedSidekiqWorker.balanced_queue_name(:deliver_emails)
          job = Sidekiq::Queues.jobs_by_queue[queue_name]
          expect(job.last['args'][0]['performable'].include?('notify_change_agent_on_cab_submit')).to be_truthy
        end
      end

      it 'Should throw error when change is closed' do
        allow_any_instance_of(User).to receive(:has_change_permission?).and_return(true)
        allow(@controller).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
        change1 = create_change
        change1.status = Itil::ChangeConstants::CLOSED
        change1.save(validate: false)
        req_payload = create_approval_groups_payload(@user.id)
        post :create, params: construct_params({ change_id: change1.display_id, approval_groups: req_payload, version: 'private' })[:params]
        assert_response(400)
        expect(parsed_response['errors'][0]['message']).to eql("You can't perform this action on a closed change")
      end

      it 'Should throw error when change is soft deleted' do
        allow_any_instance_of(User).to receive(:has_change_permission?).and_return(true)
        allow(@controller).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
        change1 = create_change
        change1.deleted = true
        change1.save!
        req_payload = create_approval_groups_payload(@user.id)
        post :create, params: construct_params({ change_id: change1.display_id, approval_groups: req_payload, version: 'private' })[:params]
        assert_response(400)
        expect(parsed_response['errors'][0]['message']).to eql("You can't perform this action on a deleted change")
      end
    end

    context 'Update approval group cases' do
      def rpc_name
        :UpdateApprovalSet
      end

      it 'should update name of the existing approval group' do
        mocked_response_hash = private_approval_chain_microservice_response(user: @user)
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        put :update, params: construct_params({ change_id: @change.display_id, id: 1, name: Faker::Lorem.sentence , version: 'private' })[:params]
        assert_response(200)
      end

      it 'should add approvers to approval group' do
        mocked_response_hash = private_approval_chain_microservice_response(user: @user)
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        put :update, params: construct_params({ change_id: @change.display_id, id: 1, notified_to: [@user.id], email_content: Faker::Lorem.sentence, version: 'private' })[:params]
        assert_response(200)
      end

      it 'should update approval type of the approval group' do
        mocked_response_hash = private_approval_chain_microservice_response(user: @user)
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        put :update, params: construct_params({ change_id: @change.display_id, id: 1, approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone),  version: 'private' })[:params]
        assert_response(200)
      end

      it 'should add other approvers when block_self_approvals flag is enabled' do
        approver = add_test_agent
        allow(User).to receive(:current).and_return(@user)
        allow_any_instance_of(Account).to receive(:block_self_approvals?).and_return(true)
        mocked_response_hash = private_approval_chain_microservice_response(user: approver)
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        put :update, params: construct_params({ change_id: @change.display_id, id: 1, notified_to: [approver.id], email_content: Faker::Lorem.sentence, version: 'private' })[:params]
        assert_response(200)
      end

      it 'should throw error for invaid change' do
        put :update, params: construct_params({ change_id: @account.itil_changes.last.id + 1, id: 1, name: Faker::Lorem.sentence , version: 'private' })[:params]
        assert_response(404)
      end

      it 'Should throw error when change is closed' do
        change1 = create_change
        change1.status = Itil::ChangeConstants::CLOSED
        change1.save(validate: false)
        post :create, params: construct_params({ change_id: change1.display_id, name: Faker::Lorem.sentence , version: 'private' })[:params]
        assert_response(400)
        expect(parsed_response['errors'][0]['message']).to eql("You can't perform this action on a closed change")
      end

      it 'should throw error when approval status is udpated' do
        put :update, params: construct_params({ change_id: @change.display_id, id: 1, approval_status: 3, version: 'private' })[:params]
        assert_response(400)
        expect(parsed_response['errors'][0]['code']).to eql('invalid_field')
        expect(parsed_response['errors'][0]['field']).to eql('approval_status')
      end

      it 'should throw error when self approval is blocked' do
        allow(User).to receive(:current).and_return(@user)
        allow_any_instance_of(User).to receive(:admin_tasks).and_return(false)
        allow_any_instance_of(Account).to receive(:block_self_approvals?).and_return(true)
        put :update, params: construct_params({ change_id: @change.display_id, id: 1, notified_to: [@user.id], email_content: Faker::Lorem.sentence, version: 'private' })[:params]
        assert_response(400)
        expect(parsed_response['errors'][0]['code']).to eql('invalid_value')
        expect(parsed_response['errors'][0]['field']).to eql('notified_to')
        expect(parsed_response['errors'][0]['message']).to eql('Approvers List Empty/Self Approvals Blocked')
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

    def rpc_name
      :UpdateApprovalSet
    end

    before(:each) do
      stub_public_api
      @user = add_test_agent
      @change = create_change
    end

    context 'List approval groups' do

      def rpc_name
        :ListApprovalSets
      end

      it 'should render approval_group list response' do
        mocked_response_hash = public_list_approval_groups_response
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        get :index, params: controller_params(change_id: @change.display_id, version: 'public')[:params]
        assert_response(200)
        validate_json_schema(:public_list_approval_groups, JSON.parse(response.body))
      end
    end

    context 'Cancel approval group' do

      it 'should cancel the approval group' do
        mocked_response_hash = public_approval_groups_microservice_response
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        put :update, params: construct_params({ change_id: @change.display_id, id: 1, approval_status: 3,  version: 'public' })[:params]
        assert_response(200)
      end

      it 'should throw validation when status is updated along with other fields' do
        put :update, params: construct_params({ change_id: @change.display_id, id: 1, approval_status: 3, name: Faker::Lorem.sentence, version: 'public' })[:params]
        assert_response(400)
        expect(parsed_response['errors'][0]['code']).to eql('invalid_value')
        expect(parsed_response['errors'][0]['field']).to eql('approval_status')
        expect(parsed_response['errors'][0]['message']).to eql('Approval group status cannot be updated along with other attributes')
      end

      it 'should throw validation when invalid status value is updated' do
        put :update, params: construct_params({ change_id: @change.display_id, id: 1, approval_status: 1, version: 'public' })[:params]
        assert_response(400)
        expect(parsed_response['errors'][0]['code']).to eql('invalid_value')
        expect(parsed_response['errors'][0]['field']).to eql('approval_status')
        expect(parsed_response['errors'][0]['message']).to eql("It should be one of these values: '3'")
      end
    end

    context 'Update approval group' do

      it 'should update name of the existing approval group' do
        mocked_response_hash = public_approval_groups_microservice_response
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        put :update, params: construct_params({ change_id: @change.display_id, id: 1, name: Faker::Lorem.sentence,  version: 'public' })[:params]
        assert_response(200)
      end

      it 'should add approvers to approval group' do
        approver = add_test_agent
        mocked_response_hash = public_approval_groups_microservice_response
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        put :update, params: construct_params({ change_id: @change.display_id, id: 1, approver_ids: [approver.id], email_content: Faker::Lorem.sentence,  version: 'public' })[:params]
        assert_response(200)
      end

      it 'should add approvers with delegatee to approval group' do
        delegatee_user = add_test_agent
        mocked_response_hash = public_approval_groups_microservice_response
        mocked_response_hash[:approval_group][:approvals][0][:delegatee_id] = delegatee_user.id
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        put :update, params: construct_params({ change_id: @change.display_id, id: 1, approver_ids: [@user.id], email_content: Faker::Lorem.sentence,  version: 'public' })[:params]
        assert_response(200)
      end

      it 'should update approval type of the approval group' do
        mocked_response_hash = public_approval_groups_microservice_response
        GrpcMock.stub_request(rpc_endpoint('approval_sets')).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        put :update, params: construct_params({ change_id: @change.display_id, id: 1, approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone),  version: 'public' })[:params]
        assert_response(200)
      end

      it 'should throw validation for invalid approval type' do
        put :update, params: construct_params({ change_id: @change.display_id, id: 1, approval_type: 10,  version: 'public' })[:params]
        assert_response(400)
      end

      it 'should throw error for invaid change' do
        put :update, params: construct_params({ change_id: @account.itil_changes.last.id + 1, id: 1, name: Faker::Lorem.sentence , version: 'public' })[:params]
        assert_response(404)
      end

      it 'Should throw error when change is closed' do
        change1 = create_change
        change1.status = Itil::ChangeConstants::CLOSED
        change1.save(validate: false)
        post :update, params: construct_params({ change_id: change1.display_id, id: 1, name: Faker::Lorem.sentence , version: 'public' })[:params]
        assert_response(400)
        expect(parsed_response['errors'][0]['message']).to eql("You can't perform this action on a closed change")
      end

      it 'should throw error when self approval is blocked' do
        allow(User).to receive(:current).and_return(@user)
        allow_any_instance_of(User).to receive(:admin_tasks).and_return(false)
        allow_any_instance_of(Account).to receive(:block_self_approvals?).and_return(true)
        put :update, params: construct_params({ change_id: @change.display_id, id: 1, approver_ids: [@user.id] , version: 'public' })[:params]
        assert_response(400)
        expect(parsed_response['errors'][0]['code']).to eql('invalid_value')
        expect(parsed_response['errors'][0]['field']).to eql('approver_ids')
        expect(parsed_response['errors'][0]['message']).to eql('Approvers List Empty/Self Approvals Blocked')
      end
    end
  end
end

# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Change::ChangeApprovalsController, type: :controller, v2_controller: true do
  routes { Change::Engine.routes }

  include UsersHelper
  include Itil::ChangeHelper
  include ControllerTestHelper
  include Itil::ApprovalHelper
  include Cmdb::CmdbTestHelper
  include StateFlowHelper
  include Itil::ApprovalsV2MicroserviceHelper
  include Itil::ApprovalsMicroserviceHelper
  include WorkspacesHelper

  let(:change) { create_change }

  def wrap_cname(params)
    { change_approval: params }
  end

  describe 'private api' do

    before(:each) do
      setup
      stub_private_api
      @account.reload.make_current
      ci_role = Role.find_by(name: 'IT Agent').id
      accessible_workspace = Workspace.primary_workspace.make_current
      ws_info = {
        workspace_info: [
          { workspace_id: accessible_workspace.display_id, observer_of: [], member_of: [], roles:[{ role_id: ci_role }] }
        ]
      }
      @user = add_test_esm_agent(@account, ws_info)
      login_as(@user)
      @change = create_change
    end

    it 'approvals index' do
      approval = create_approval(approvable: @change, member_id: @user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
      approval.remark = nil
      approval.save!
      allow(@controller).to receive(:is_native_mobile?).and_return(true)
      get(:index, params: controller_params(change_id: @change.display_id)[:params])
      result = JSON.parse(response.body)
      expect(result['approvals'][0]['id']).to eq(approval.id)
      expect(response).to be_successful
    end

    it 'should return access denied when no permission as approval list does not have current user' do
      agent = add_test_agent
      create_approval(approvable: @change, member_id: agent.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
      allow(@controller).to receive(:view_change_permission?).and_return(false)
      allow(@controller).to receive(:is_native_mobile?).and_return(true)
      get(:index, params: controller_params(change_id: @change.display_id)[:params])
      expect(JSON.parse(response.body)['code']).to eq('access_denied')
    end

    it 'should be able to access the approval list if the approval is raised for the given user' do
      approval = create_approval(approvable: @change, member_id: @user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], remark: [])
      allow(@controller).to receive(:view_change_permission?).and_return(false)
      allow(@controller).to receive(:is_native_mobile?).and_return(true)
      get :index, params: controller_params(change_id: @change.display_id)[:params]
      response.should be_successful
      result = JSON.parse(response.body)
      expect(result['approvals'][0]['id']).to eq(approval.id)
    end

    it 'should return nil when change id is not present in param' do
      create_approval(approvable: @change, member_id: @user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
      allow(@controller).to receive(:is_native_mobile?).and_return(true)
      get(:index, params: controller_params(change_id: nil)[:params])
      expect(response.body).to eq('')
    end

    it 'should get index' do
      expect(get: "api/_/changes/#{@change.display_id}/approvals").to route_to(version: 'private', format: 'json', controller: 'change/change_approvals', action: 'index', change_id: "#{@change.display_id}")
    end

    context 'when user has approval access and not private api' do
      before do
        allow(@controller).to receive(:private_api?).and_return(false)
        allow(@controller).to receive(:user_can_view_approval_list?).and_return(true)
      end

      it 'returns 200' do
        get(:index, params: controller_params(change_id: @change.display_id)[:params])
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end
    end

    context 'when user does not have approval access' do
      before do
        allow(@controller).to receive(:private_api?).and_return(false)
        allow(@controller).to receive(:mobile_request_for_index?).and_return(true)
        allow(@controller).to receive(:user_can_view_approval_list?).and_return(false)
      end

      it 'returns 403 Forbidden' do
        get(:index, params: controller_params(change_id: @change.display_id)[:params])
        expect(response).to have_http_status(403)
        expect(JSON.parse(response.body)['code']).to eq('access_denied')
      end
    end

    context 'when private API and user in approval list' do
      before do
        allow(@controller).to receive(:is_native_mobile?).and_return(true)
        allow(@controller).to receive(:private_api?).and_return(true)
        allow(@controller).to receive(:user_in_approval_list?).and_return(true)
      end

      it 'returns 200 OK' do
        approval = create_approval(approvable: @change, member_id: @user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        approval.remark = nil
        approval.save!
        get(:index, params: controller_params(change_id: @change.display_id)[:params])
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        result = JSON.parse(response.body)
        expect(result['approvals'][0]['id']).to eq(approval.id)
      end
    end

    context 'when private API and user not in approval list' do
      before do
        allow(@controller).to receive(:private_api?).and_return(true)
        allow(@controller).to receive(:user_can_view_approval_list?).and_return(false)
      end

      it 'returns 403 Forbidden' do
        get(:index, params: controller_params(change_id: @change.display_id)[:params])
        expect(response).to have_http_status(403)
        expect(JSON.parse(response.body)['code']).to eq('access_denied')
      end
    end

    context '#cancel' do
      it 'should verify approval cancel flow' do
        status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
        approval = create_approval(approvable: change, member_id: @user.id, status: status, remark: [[status, Faker::Lorem.paragraph, Time.now.to_i ]])
        put(:cancel, params: controller_params(id: approval.id, change_id: change.display_id)[:params])
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        actual_res = JSON.parse(response.body)
        resp = Itil::ApprovalBlueprint.render_as_hash(approval.reload, view: :private_index, root: :approval, meta: ({ approval_status: approval.approvable.approval_status }))
        resp[:approval][:updated_at] = resp[:approval][:updated_at].to_time
        resp[:approval][:status][:name] = resp[:approval][:status][:name].to_s
        expect(resp.with_indifferent_access).to(eq(actual_res))
      end

      it 'should verify approval cancel flow when request is already approved' do
        status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved]
        approval = create_approval(approvable: change, member_id: @user.id, status: status, remark: [[status, Faker::Lorem.paragraph, Time.now.to_i ]])
        put(:cancel, params: controller_params(id: approval.id, change_id: change.display_id)[:params])
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      context 'privilege' do
        before(:each) do
          custom_role_without_change = create_role({ name: 'restricted change edit role', privilege_list: @user.abilities - [:create_changes, :delete_changes, :admin_tasks] } )
          @restricted_user = add_agent(@account, { role_ids: ["#{custom_role_without_change.id}"], privileges: custom_role_without_change.privileges })
          @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(@restricted_user.single_access_token, 'X')
        end

        it 'should cancel approval when approval entity is created by agent' do
          status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
          approval = create_approval(approvable: change, member_id: @user.id, status: status, remark: [[status, Faker::Lorem.paragraph, Time.now.to_i ]])
          approval.user_id = @restricted_user.id
          approval.save
          put(:cancel, params: controller_params(id: approval.id, change_id: change.display_id)[:params])
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          actual_res = JSON.parse(response.body)
          resp = Itil::ApprovalBlueprint.render_as_hash(approval.reload, view: :private_index, root: :approval, meta: ({ approval_status: approval.approvable.approval_status }))
          resp[:approval][:updated_at] = resp[:approval][:updated_at].to_time
          resp[:approval][:status][:name] = resp[:approval][:status][:name].to_s
          expect(resp.with_indifferent_access).to(eq(actual_res))
        end

        it 'should not cancel approval if agent is not having delete + admin tasks privileges' do
          status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
          approval = create_approval(approvable: change, member_id: @user.id, status: status, remark: [[status, Faker::Lorem.paragraph, Time.now.to_i ]])
          put(:cancel, params: controller_params(id: approval.id, change_id: change.display_id)[:params])
          expect(response).to have_http_status(403)
        end

        it 'should not cancel approval if agent is having delete access in one workspace but not the workspace of the @item' do
          new_workspace = create_workspace(name: 'IT Equivalent', template_type: :it)
          # add delete privilege to user for new workspace
          # do not add delete privilege to user for primary workspace
          role = create_role(name: 'IT Agent', privilege_list: [:create_changes, :edit_changes, :view_changes, :delete_changes])
          role2 = create_role(name: 'IT Agent', privilege_list: [:create_changes, :edit_changes, :view_changes])
          ws_info = {
            workspace_info: [
              { workspace_id: new_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id }] },
              { workspace_id: Workspace.primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: role2.id }] }
            ]
          }
          agent = add_agent(@account, ws_info)
          allow(@controller).to receive(:current_user).and_return(agent)
          status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
          approval = create_approval(approvable: change, member_id: @user.id, status: status, remark: [[status, Faker::Lorem.paragraph, Time.now.to_i]])
          put(:cancel, params: controller_params(id: approval.id, change_id: change.display_id)[:params])
          expect(response).to have_http_status(403)
        end
      end
    end

    context '#resend' do
      it 'should verify approval resend flow' do
        status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
        approval = create_approval(approvable_id: change.id, member_id: @user.id, remark: [[status, Faker::Lorem.paragraph, Time.now.to_i ]])
        put(:resend, params: controller_params(id: approval.id, change_id: change.display_id)[:params])
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        actual_res = JSON.parse(response.body)
        resp = Itil::ApprovalBlueprint.render_as_hash(approval.reload, view: :private_index, root: :approval)
        resp[:approval][:updated_at] = resp[:approval][:updated_at].to_time
        resp[:approval][:status][:name] = resp[:approval][:status][:name].to_s
        expect(resp.with_indifferent_access).to(eq(actual_res))
      end

      it 'should verify approval resend flow when request is already approved' do
        status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
        approval = create_approval(approvable_id: change.id, member_id: @user.id, remark: [[status, Faker::Lorem.paragraph, Time.now.to_i ]])
        allow_any_instance_of(Itil::Approval).to receive(:send_reminder).and_return(false)
        put(:resend, params: controller_params(id: approval.id, change_id: change.display_id)[:params])
        expect(response).to have_http_status(500)
      end
    end

    context '#service_owners' do
      it 'should verify empty response' do
        get(:service_owners, params: controller_params(change_id: change.display_id)[:params])
        expect(JSON.parse(response.body)).to match_json_expression({ approval_agents: [] })
      end

      it 'should verify response data with service owners' do
        ci = create_config_item(agent_id: @user.id)
        change.update(strong_params(cmdb_requests_attributes: { item_ids: "#{ci.id}", type: Cmdb::Request::ITEM_TYPE[:cmdb_service] }))
        get(:service_owners, params: controller_params(change_id: change.display_id)[:params])
        expect(JSON.parse(response.body)).to match_json_expression({ approval_agents: [{ name: @user.name, id: @user.id, selected: nil, email: @user.email }] })
      end

      it 'should verify response data with service owners with already selected agent' do
        ci = create_config_item(agent_id: @user.id)
        ci_two = create_config_item
        chn = create_change
        create_approval(approvable: chn, member_id: @user.id, remark: [[Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], Faker::Lorem.paragraph, Time.now.to_i ]])
        chn.update(strong_params(cmdb_requests_attributes: { item_ids: "#{ci.id},#{ci_two.id}", type: Cmdb::Request::ITEM_TYPE[:cmdb_service] }))
        get(:service_owners, params: controller_params(change_id: chn.display_id)[:params])
        expect(JSON.parse(response.body)).to match_json_expression({ approval_agents: [{ name: @user.name, id: @user.id, selected: true, email: @user.email }] })
      end
    end

    context '#cab_members' do
      it 'should verify cab id not sent in the request' do
        get(:cab_members, params: controller_params(change_id: change.display_id)[:params])
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('cab_id', :missing_field,  message: 'This field cannot be empty')])
      end

      it 'should verify cab id not sent in the request' do
        get(:cab_members, params: controller_params(change_id: change.display_id, cab_id: Time.now.to_i)[:params])
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('cab_id', :'invalid_cab_id',  code: :invalid_value)])
      end

      context 'valid' do
        before(:each) do
          @cab = current_account.cabs.create(name: Faker::Name.name, description: Faker::Lorem.paragraph)
        end

        it 'should verify group members empty response for a cab group' do
          get(:cab_members, params: controller_params(change_id: change.display_id, cab_id: @cab.id)[:params])
          expect(JSON.parse(response.body)).to match_json_expression({ approval_agents: [] })
        end

        it 'should verify group members response for a cab group' do
          @cab.agent_groups.create(user_id: @user.id)
          get(:cab_members, params: controller_params(change_id: change.display_id, cab_id: @cab.id)[:params])
          expect(JSON.parse(response.body)).to match_json_expression({ approval_agents: [{ name: @user.name, id: @user.id, selected: false, email: @user.email }] })
        end

      end
    end

    context 'when privilege is not present' do
      before(:each) do
        custom_role_without_change = create_role({ name: 'restricted change edit role', privilege_list: @user.abilities - [:edit_changes] } )
        restricted_user = add_agent(@account, { role_ids: ["#{custom_role_without_change.id}"], privileges: custom_role_without_change.privileges })
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
      end

      it 'should not create approval for change' do
        post(:create, params: construct_params({ change_id: change.display_id }, create_approval_payload(@user.id))[:params])
        expect(response).to have_http_status(403)
      end

      it 'should not cancel approval' do
        change = create_change
        status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
        approval = create_approval(approvable: change, member_id: @user.id, status: status, remark: [[status, Faker::Lorem.paragraph, Time.now.to_i ]])
        put(:cancel, params: controller_params(id: approval.id, change_id: change.display_id)[:params])
        expect(response).to have_http_status(403)
      end

      it 'should not resend approval' do
        status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
        approval = create_approval(approvable_id: change.id, member_id: @user.id, remark: [[status, Faker::Lorem.paragraph, Time.now.to_i ]])
        put(:resend, params: controller_params(id: approval.id, change_id: change.display_id)[:params])
        expect(response).to have_http_status(403)
      end

      it 'should not get service owners' do
        get(:service_owners, params: controller_params(change_id: change.display_id)[:params])
        expect(response).to have_http_status(403)
      end

      it 'should not get group members' do
        get(:cab_members, params: controller_params(change_id: change.display_id)[:params])
        expect(response).to have_http_status(403)
      end
    end

    context '#create' do
      it 'should create approval for change' do
        payload = create_approval_payload(@user.id)
        post(:create, params: construct_params({ change_id: change.display_id }, payload)[:params])
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should create approval for change and verify cab email sent to the agent' do
        payload = create_approval_payload(@user.id)
        change.owner_id = @agent.id
        change.save
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          post(:create, params: construct_params({ change_id: change.display_id }, payload)[:params])
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          job = Sidekiq::Queues.jobs_by_queue['deliver_emails_trial']
          success = false
          job.each do |value|
            next unless value['args'][0]['performable'].include?('notify_change_agent_on_cab_submit')
            success = true
            break
          end
          expect(success).to be_eql(true)
        end
      end

      it 'should not create approval when cab approval is locked' do
        state_flow = create_state_flow(StateMachine::StateFlow::STATES[:active])
        state_flow.state_properties = { 'field_lock_config': { '1': [Itil::ChangeConstants::APPROVAL_FREEZE_CONFIG[:new_approval][1]] } }
        state_flow.save

        change_item = create_change
        change_item.update(state_flow_id: state_flow.id)

        payload = create_approval_payload(@user.id)
        post(:create, params: construct_params({ change_id: change_item.display_id }, payload)[:params])
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        field_name = Itil::ChangeConstants::APPROVAL_FREEZE_CONFIG[:new_approval][0]
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('cab_approval', nil, append_msg: I18n.t('change_lifecycle.frozen_field_error',  field: I18n.t(field_name) ), code: :violated_change_lifecycle)])
      end
    end

    context '#query_approval' do
      before(:each) do
        @obj = create_change
      end

      it 'should not fetch approval for invalid change' do
        # API should fail for closed change
        allow_any_instance_of(Itil::Change).to receive(:status).and_return(6)

        get(:query_approval, params: controller_params(change_id: @obj.display_id)[:params])
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)).to eq({})
      end

      it 'should not fetch approval for user without change module access' do
        allow_any_instance_of(User).to receive(:has_change_permission?).and_return(false)

        get(:query_approval, params: controller_params(change_id: @obj.display_id)[:params])
        expect(response).to have_http_status(403)
        expect(JSON.parse(response.body)['code']).to eq('access_denied')
      end

      it ' should fetch empty approval for change with no approvals for current user' do
        get(:query_approval, params: controller_params(change_id: @obj.display_id)[:params])
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)).to eq({})
      end

      it 'should fetch current user approval of the change' do
        approval = create_approval(approvable: @obj, member_id: @user.id,
                                   status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        approval.remark = nil
        approval.save!

        get(:query_approval, params: controller_params(change_id: @obj.display_id)[:params])
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        result = JSON.parse(response.body)['approval']
        expect(result['id']).to eq(approval.id)
        expect(result['member_id']).to eq(@user.id)
        expect(result['change_id']).to eq(@obj.display_id)
      end

    end
  end

  describe 'public api' do
    before(:each) do
      setup
      stub_public_api
      @user = add_test_agent
      login_as(@user)
      @change = create_change
    end

    it 'should retrun access_denied when request is from public api' do
      create_approval(approvable: @change, member_id: @user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
      get(:index, params: controller_params(change_id: @change.display_id)[:params])
      expect(JSON.parse(response.body)['code']).to eq('access_denied')
    end
  end

  describe 'Approvals microservice cases' do
    describe 'Private api cases' do
      setup :activate_authlogic

      def client_type
        Approvals::V1::Private::Client
      end

      def service_name
        :Private
      end

      before(:each) do
        stub_private_api
        allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
        @user = add_test_agent
        login_as(@user)
        @change = create_change
      end

      context 'List approvals cases' do
        def rpc_name
          :ListApprovals
        end

        it 'Should list change approvals without delegatee information' do
          mocked_response_hash = private_list_approvals_microservice_response(user: @user)
          GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
          allow(@controller).to receive(:is_native_mobile?).and_return(false)
          allow(@controller).to receive(:view_change_permission?).and_return(true)
          allow(@controller).to receive(:allowed_to_access?).and_return(true)
          allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
          get :index, params: controller_params(change_id: @change.display_id)[:params]
          assert_response(200)
          validate_json_schema(:private_list_approvals, JSON.parse(response.body))
        end

        it 'Should list change approvals with delegatee, approval_level_status, response_time, first_responder_id, last_reminded_at information - non mobile request' do
          delegatee_user = add_test_agent
          base_resp = private_approval_microservice_base_response(user: @user).merge(delegatee_id: delegatee_user.id, last_reminded_at: Time.now.utc.iso8601)
          base_resp[:response_details].merge!(response_time: Time.now.utc.iso8601, first_responder_id: @user.id)
          mocked_response_hash = private_list_approvals_microservice_response(response: base_resp)
          GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
          allow(@controller).to receive(:is_native_mobile?).and_return(false)
          allow(@controller).to receive(:view_change_permission?).and_return(true)
          allow(@controller).to receive(:allowed_to_access?).and_return(true)
          allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
          get :index, params: controller_params(change_id: @change.display_id)[:params]
          assert_response(200)
          validate_json_schema(:private_list_approvals, JSON.parse(response.body))
        end

        it 'Should list change approvals without any issues when user information is not available' do
          new_user = add_test_agent
          delegatee_user = add_test_agent
          base_resp = private_approval_microservice_base_response(user: new_user).merge(delegatee_id: delegatee_user.id, last_reminded_at: Time.now.utc.iso8601)
          base_resp[:response_details].merge!(response_time: Time.now.utc.iso8601, first_responder_id: @user.id)
          mocked_response_hash = private_list_approvals_microservice_response(response: base_resp)
          GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
          new_user.delete
          delegatee_user.delete
          allow(@controller).to receive(:is_native_mobile?).and_return(false)
          allow(@controller).to receive(:view_change_permission?).and_return(true)
          allow(@controller).to receive(:allowed_to_access?).and_return(true)
          allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
          get :index, params: controller_params(change_id: @change.display_id)[:params]
          assert_response(200)
          validate_json_schema(:private_list_approvals, JSON.parse(response.body))
        end

        it 'Should list change approvals with delegatee, approval_level_status, response_time, first_responder_id, last_reminded_at information - mobile request' do
          delegatee_user = add_test_agent
          base_resp = private_approval_microservice_base_response(user: @user).merge(delegatee_id: delegatee_user.id, last_reminded_at: Time.now.utc.iso8601)
          base_resp[:response_details].merge!(response_time: Time.now.utc.iso8601, first_responder_id: @user.id)
          mocked_response_hash = private_list_approvals_microservice_response(response: base_resp)
          GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
          allow(@controller).to receive(:is_native_mobile?).and_return(true)
          allow(@controller).to receive(:view_change_permission?).and_return(true)
          allow(@controller).to receive(:allowed_to_access?).and_return(true)
          allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
          get :index, params: controller_params(change_id: @change.display_id)[:params]
          assert_response(200)
          validate_json_schema(:private_list_approvals, JSON.parse(response.body))
        end
      end

      context 'Create approvals cases' do
        def rpc_name
          :CreateApproval
        end

        it 'Should render create change approval response without delegatee information' do
          mocked_response_hash = private_create_approval_microservice_response(user: @user)
          GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
          allow(@controller).to receive(:is_native_mobile?).and_return(false)
          allow(@controller).to receive(:view_change_permission?).and_return(true)
          allow(@controller).to receive(:allowed_to_access?).and_return(true)
          allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
          req_payload = create_approval_payload(@user.id).merge(email_content: 'This is a test email content')
          allow_any_instance_of(User).to receive(:privilege?).and_return(true)
          post :create, params: construct_params({ change_id: @change.display_id }, req_payload)[:params], format: :json
          assert_response(200)
          validate_json_schema(:private_create_approval, JSON.parse(response.body))
        end

        it 'Should not render create change approval response when block self approval is enabled' do
          allow_any_instance_of(Account).to receive(:block_self_approvals?).and_return(true)
          mocked_response_hash = private_create_approval_microservice_response(user: @user)
          GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
          allow(@controller).to receive(:is_native_mobile?).and_return(false)
          allow(@controller).to receive(:view_change_permission?).and_return(true)
          allow(@controller).to receive(:allowed_to_access?).and_return(true)
          allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
          req_payload = create_approval_payload(@user.id).merge(email_content: 'This is a test email content')
          allow_any_instance_of(User).to receive(:privilege?) do |_user, privilege, *_args|
            (privilege == :admin_tasks) ? false : true
          end
          post :create, params: construct_params({ change_id: @change.display_id }, req_payload)[:params], format: :json
          assert_response(400)
          expect(parsed_response['code']).to eq('self_approval_error')
        end

        it 'Should render create change approval response with delegatee information, approval_level_status, response_time, first_responder_id, last_reminded_at information' do
          delegatee_user = add_test_agent
          base_resp = private_approval_microservice_base_response(user: @user).merge(delegatee_id: delegatee_user.id, last_reminded_at: Time.now.utc.iso8601)
          base_resp[:response_details].merge!(response_time: Time.now.utc.iso8601, first_responder_id: @user.id)
          mocked_response_hash = private_create_approval_microservice_response(response: base_resp)
          GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
          allow(@controller).to receive(:is_native_mobile?).and_return(false)
          allow(@controller).to receive(:view_change_permission?).and_return(true)
          allow(@controller).to receive(:allowed_to_access?).and_return(true)
          allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
          req_payload = create_approval_payload(@user.id).merge(email_content: 'This is a test email content')
          allow_any_instance_of(User).to receive(:privilege?).and_return(true)
          post :create, params: construct_params({ change_id: @change.display_id }, req_payload)[:params], format: :json
          assert_response(200)
          validate_json_schema(:private_create_approval, JSON.parse(response.body))
        end

        it 'Should render create change approval response without any issues when user information is not available' do
          new_user = add_test_agent
          delegatee_user = add_test_agent
          base_resp = private_approval_microservice_base_response(user: new_user).merge(delegatee_id: delegatee_user.id, last_reminded_at: Time.now.utc.iso8601)
          base_resp[:response_details].merge!(response_time: Time.now.utc.iso8601, first_responder_id: @user.id)
          mocked_response_hash = private_create_approval_microservice_response(response: base_resp)
          GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
          new_user.delete
          delegatee_user.delete
          allow(@controller).to receive(:is_native_mobile?).and_return(false)
          allow(@controller).to receive(:view_change_permission?).and_return(true)
          allow(@controller).to receive(:allowed_to_access?).and_return(true)
          allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
          req_payload = create_approval_payload(@user.id).merge(email_content: 'This is a test email content')
          allow_any_instance_of(User).to receive(:privilege?).and_return(true)
          post :create, params: construct_params({ change_id: @change.display_id }, req_payload)[:params], format: :json
          assert_response(200)
          validate_json_schema(:private_create_approval, JSON.parse(response.body))
        end
      end

      context 'Cancel approval cases' do
        def rpc_name
          :CancelApproval
        end

        it 'Should render cancel change approval response without delegatee information' do
          mocked_response_hash = private_cancel_approval_microservice_response(user: @user)
          GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
          allow(@controller).to receive(:is_native_mobile?).and_return(false)
          allow(@controller).to receive(:view_change_permission?).and_return(true)
          allow(@controller).to receive(:allowed_to_access?).and_return(true)
          allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
          allow_any_instance_of(User).to receive(:privilege?).and_return(true)
          put :cancel, params: controller_params(id: 1, change_id: @change.display_id)[:params], format: :json
          assert_response(200)
          validate_json_schema(:private_cancel_approval, JSON.parse(response.body))
        end

        it 'Should render cancel change approval response with delegate, approval_level_status, response_time, first_responder_id, last_reminded_at information' do
          delegatee_user = add_test_agent
          base_resp = private_approval_microservice_base_response(user: @user).merge(delegatee_id: delegatee_user.id, last_reminded_at: Time.now.utc.iso8601)
          base_resp[:response_details].merge!(response_time: Time.now.utc.iso8601, first_responder_id: @user.id)
          mocked_response_hash = private_cancel_approval_microservice_response(response: base_resp)
          GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
          allow(@controller).to receive(:is_native_mobile?).and_return(false)
          allow(@controller).to receive(:view_change_permission?).and_return(true)
          allow(@controller).to receive(:allowed_to_access?).and_return(true)
          allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
          allow_any_instance_of(User).to receive(:privilege?).and_return(true)
          put :cancel, params: controller_params(id: 1, change_id: @change.display_id)[:params], format: :json
          assert_response(200)
          validate_json_schema(:private_cancel_approval, JSON.parse(response.body))
        end

        it 'Should render cancel change approval response without any issues when user information is not available' do
          new_user = add_test_agent
          delegatee_user = add_test_agent
          base_resp = private_approval_microservice_base_response(user: new_user).merge(delegatee_id: delegatee_user.id, last_reminded_at: Time.now.utc.iso8601)
          base_resp[:response_details].merge!(response_time: Time.now.utc.iso8601, first_responder_id: @user.id)
          mocked_response_hash = private_cancel_approval_microservice_response(response: base_resp)
          GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
          new_user.delete
          delegatee_user.delete
          allow(@controller).to receive(:is_native_mobile?).and_return(false)
          allow(@controller).to receive(:view_change_permission?).and_return(true)
          allow(@controller).to receive(:allowed_to_access?).and_return(true)
          allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
          allow_any_instance_of(User).to receive(:privilege?).and_return(true)
          put :cancel, params: controller_params(id: 1, change_id: @change.display_id)[:params], format: :json
          assert_response(200)
          validate_json_schema(:private_cancel_approval, JSON.parse(response.body))
        end

        context 'parallel_approvals enabled' do
          def rpc_name
            :CancelApprovalV2
          end

          it 'Should render cancel ticket approval response with chain info when parallel_approvals flag is enabled', testID: '61735911' do
            allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
            mocked_response_hash = private_approval_chain_microservice_response(user: @user)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:view_change_permission?).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            allow_any_instance_of(User).to receive(:privilege?).and_return(true)
            allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
            put :cancel, params: controller_params(id: 1, change_id: @change.display_id)[:params], format: :json
            assert_response(200)
          end
        end
      end

      context 'Cab members endpoint cases' do
        def client_type
          Approvals::V1::Private::Client
        end

        def service_name
          :Private
        end

        def rpc_name
          :FilterMultipleApproval
        end

        before(:each) do
          allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
          @cab = current_account.cabs.create(name: Faker::Name.name, description: Faker::Lorem.paragraph)
          @cab.agent_groups.create(user_id: @user.id)
        end

        it 'Should render cab_members endpoint response', testID: %w(61715971) do
          allow(@controller).to receive(:is_native_mobile?).and_return(false)
          allow(@controller).to receive(:view_change_permission?).and_return(true)
          allow(@controller).to receive(:allowed_to_access?).and_return(true)
          approvals_list = []
          approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: @change.id, approvable_type: @change.class.name, member_id: @user.id })
          approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: @change.id, approvable_type: @change.class.name })
          mocked_response_hash = scoped_approvals_microservice_list_response(list_response: approvals_list)
          GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
          get :cab_members, params: controller_params(change_id: @change.display_id, cab_id: @cab.id)[:params]
          assert_response(200)
          parsed_response = JSON.parse(response.body)
          expect(parsed_response['approval_agents']).to be_present
          expect(parsed_response).to match_json_expression({ approval_agents: [{ name: @user.name, id: @user.id, selected: true, email: @user.email }] })
        end

        it 'Should render cab_members response when there is an error in microservice', testID: %w(61715971) do
          allow(@controller).to receive(:is_native_mobile?).and_return(false)
          allow(@controller).to receive(:view_change_permission?).and_return(true)
          allow(@controller).to receive(:allowed_to_access?).and_return(true)
          error = GRPC::BadStatus.new(GRPC::Core::StatusCodes::NOT_FOUND, 'Account not found', { 'error_attribute' => 'Account not found' })
          GrpcMock.stub_request(rpc_endpoint).to_raise(error)
          get :cab_members, params: controller_params(change_id: @change.display_id, cab_id: @cab.id)[:params]
          assert_response(200)
          parsed_response = JSON.parse(response.body)
          expect(parsed_response).to match_json_expression({ approval_agents: [{ name: @user.name, id: @user.id, selected: false, email: @user.email }] })
        end
      end

      context 'Service owners endpoint cases' do
        def client_type
          Approvals::V1::Private::Client
        end

        def service_name
          :Private
        end

        def rpc_name
          :FilterMultipleApproval
        end

        before(:each) do
          allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
          ci = create_config_item(agent_id: @user.id)
          @change.update(strong_params(cmdb_requests_attributes: { item_ids: "#{ci.id}", type: Cmdb::Request::ITEM_TYPE[:cmdb_service] }))
        end

        it 'Should render service_owners endpoint response', testID: %w(61715973) do
          allow(@controller).to receive(:is_native_mobile?).and_return(false)
          allow(@controller).to receive(:view_change_permission?).and_return(true)
          allow(@controller).to receive(:allowed_to_access?).and_return(true)
          approvals_list = []
          approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: @change.id, approvable_type: @change.class.name, member_id: @user.id })
          approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: @change.id, approvable_type: @change.class.name })
          mocked_response_hash = scoped_approvals_microservice_list_response(list_response: approvals_list)
          GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
          get :service_owners, params: controller_params(change_id: @change.display_id)[:params]
          assert_response(200)
          parsed_response = JSON.parse(response.body)
          expect(parsed_response['approval_agents']).to be_present
          expect(parsed_response).to match_json_expression({ approval_agents: [{ name: @user.name, id: @user.id, selected: true, email: @user.email }] })
        end

        it 'Should render service_owners response when there is an error in microservice', testID: %w(61715973) do
          allow(@controller).to receive(:is_native_mobile?).and_return(false)
          allow(@controller).to receive(:view_change_permission?).and_return(true)
          allow(@controller).to receive(:allowed_to_access?).and_return(true)
          error = GRPC::BadStatus.new(GRPC::Core::StatusCodes::NOT_FOUND, 'Account not found', { 'error_attribute' => 'Account not found' })
          GrpcMock.stub_request(rpc_endpoint).to_raise(error)
          get :service_owners, params: controller_params(change_id: @change.display_id)[:params]
          assert_response(200)
          parsed_response = JSON.parse(response.body)
          expect(parsed_response).to match_json_expression({ approval_agents: [{ name: @user.name, id: @user.id, selected: false, email: @user.email }] })
        end
      end
    end
  end

end

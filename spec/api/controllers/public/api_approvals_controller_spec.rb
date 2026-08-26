# frozen_string_literal: true

require 'spec_helper'
module Public
  RSpec.describe ApiApprovalsController, type: :controller, v2_controller: true do
    include ::UsersTestHelper
    include ::ControllerTestHelper
    include ::Ticket::TicketsTestHelper
    include Itil::ApprovalsV2MicroserviceHelper
    include Itil::ApprovalsMicroserviceHelper

    before do
      setup
      stub_public_api
      common_setup
    end
    def common_setup
      @agent = add_test_agent
      login_as(@agent)
      @ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
    end
    def wrap_cname(params)
      { api_approval: params }
    end

    def create_approval(params)
      approvable_id = if params[:approvable_type].eql?("Itil::Change")
                       params[:approvable_id] || create_change.id
                     else
                       params[:approvable_id] || create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST)).id
                     end
      parameters = {
        approvable_id: approvable_id,
        service_id: params[:service_id],
        member_id: params[:member_id], delegatee_id: ((params[:delegatee_id] or User.first.id)), deleted: false, approval_status: ((params[:status] or Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])), approvable_type: ((params[:approvable_type] or "Helpdesk::Ticket")), approval_type: ((params[:approval_type] or 1)) }
      FactoryBot.create(:itil_approvals, parameters)
    end
    def create_approval_payload(user_id, approval_type = 2)
      payload = {}
      payload[:notified_to] = [user_id]
      payload[:approval_type] = approval_type
      payload[:email_content] = Faker::Lorem.paragraph
      payload
    end
    it "update approval" do
      approval = create_approval(approvable_id: @ticket.id, member_id: @agent.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
      put(:update, construct_params(ticket_id: @ticket.display_id, approval_status: 1, remark: "done", id: approval.id))
      assert_response(200)
      actual_res = JSON.parse(response.body)
      expected_res = { reason: "success" }
      expect(expected_res.with_indifferent_access).to(eq(actual_res))
    end
    it "update approval" do
      approval = create_approval(approvable_id: @ticket.id, member_id: @agent.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
      stub_private_api
      put(:update, construct_params(ticket_id: @ticket.display_id, approval_status: 1, remark: "done", id: approval.id))
      assert_response(200)
      actual_res = JSON.parse(response.body)
      expected_res = Itil::ApprovalBlueprint.render_as_hash(approval.reload, view: :private_index, root: :approvals, meta: ({ triggerable_level: @ticket.triggerable_approval_level(@ticket), approval_type: @ticket.approval_type }))
      match_response(expected_res[:approvals], actual_res["approvals"][0])
    end
    it "update approval" do
      begin
        (allow_any_instance_of(Itil::Approval).to receive(:save).and_return(false)
        approval = create_approval(approvable_id: @ticket.id, member_id: @agent.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        put(:update, construct_params(ticket_id: @ticket.display_id, approval_status: 1, remark: "done", id: approval.id))
        match_json(message: "We're sorry, but something went wrong.")
        assert_response(500))
      ensure

      end
    end
    it "update approval" do
      begin
        (user = add_test_agent
        approval = create_approval(approvable_id: @ticket.id, member_id: @agent.id, delegatee_id: user.id)
        put(:update, construct_params(id: approval.id, approval_status: 1, remark: ""))
        approval.reload
        expect(nil).to(eq(approval.remark.last[3]))
        assert_response(200))
      ensure
        (approval.destroy
        user.destroy)
      end
    end
    it "update approval" do
      begin
        (user = add_test_agent
        approval = create_approval(approvable_id: @ticket.id, member_id: user.id, delegatee_id: @agent.id)
        put(:update, construct_params(id: approval.id, approval_status: 1, remark: ""))
        approval.reload
        expect(true).to(eq(approval.remark.last[3].key?(:delegatee_id))))
      ensure
        (approval.destroy
        user.destroy)
      end
    end

    it 'should update approval and add remark without html scripts ' do
      input_remark = '>]<img src=x onerror=alert(document.domain)>'
      sanitized_remark = '>]'
      approval = create_approval(approvable_id: @ticket.id, member_id: @agent.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
      put(:update, params: construct_params(ticket_id: @ticket.display_id, approval_status: 1, remark: input_remark, id: approval.id)[:params])
      assert_response(200)
      actual_res = JSON.parse(response.body)
      expected_res = { reason: 'success' }
      approval.reload
      expect(approval.remark.last[1]).to eq(sanitized_remark)
      expect(expected_res.with_indifferent_access).to(eq(actual_res))
    end

    it 'should render 404 if approval is not found' do
      put :update, params: construct_params(ticket_id: @ticket.display_id, approval_status: 1, remark: 'done', id: Faker::Number.number(digits: 10))[:params]
      assert_response(404)
    end

    it 'should not allow update of an already approved approval' do
      approval = create_approval(approvable_id: @ticket.id, member_id: @agent.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], service_id: Faker::Number.number(digits: 10))
      put :update, params: construct_params(ticket_id: @ticket.display_id, approval_status: 1, remark: 'done', id: approval.id)[:params]
      assert_response(200)
      expect(parsed_response).to eq({'reason' => 'approved'})
    end

    it 'should not allow update if it is not in the latest level' do
      approval = create_approval(approvable_id: @ticket.id, member_id: @agent.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded], service_id: Faker::Number.number(digits: 10))
      allow_any_instance_of(Helpdesk::Ticket).to receive(:latest_approvals).and_return(Itil::Approval.none)
      put :update, params: construct_params(ticket_id: @ticket.display_id, approval_status: 1, remark: 'done', id: approval.id)[:params]
      assert_response(200)
      expect(parsed_response).to eq({'reason' => 'pending_approval'})
    end

    def match_response(resp, actual_resp)
      resp[:updated_at] = resp[:updated_at].try(:iso8601)
      resp[:remark][0][:updated_at] = resp[:remark][0][:updated_at].try(:iso8601)
      resp[:status][:name] = resp[:status][:name].to_s
      assert_equal(actual_resp, resp.with_indifferent_access)
    end

    describe 'Approvals microservice cases' do
      describe 'Private api cases' do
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
          @ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        end

        context 'Update approval cases' do
          def rpc_name
            Account.current.parallel_approvals? ? :UpdateApprovalV2 : :UpdateApproval
          end

          it 'Should render update ticket approval response without delegatee information' do
            mocked_response_hash = private_update_approval_microservice_response(user: @user)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
            put :update, params: construct_params(ticket_id: @ticket.display_id, approval_status: 1, remark: 'Approved', id: 1)[:params]
            assert_response(200)
            validate_json_schema(:private_update_approval, JSON.parse(response.body))
          end

          it 'Should render update ticket approval response with delegate, approval_level_status, response_time, first_responder_id, last_reminded_at information' do
            delegatee_user = add_test_agent
            base_resp = private_approval_microservice_base_response(user: @user).merge(delegatee_id: delegatee_user.id, last_reminded_at: Time.now.utc.iso8601)
            base_resp[:response_details].merge!(response_time: Time.now.utc.iso8601, first_responder_id: @user.id)
            mocked_response_hash = private_update_approval_microservice_response(response: base_resp)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
            put :update, params: construct_params(ticket_id: @ticket.display_id, approval_status: 1, remark: 'Approved', id: 1)[:params]
            assert_response(200)
            validate_json_schema(:private_update_approval, JSON.parse(response.body))
          end

          it 'Should render update ticket approval response without any issues when user information is not available' do
            new_user = add_test_agent
            delegatee_user = add_test_agent
            base_resp = private_approval_microservice_base_response(user: new_user).merge(delegatee_id: delegatee_user.id, last_reminded_at: Time.now.utc.iso8601)
            base_resp[:response_details].merge!(response_time: Time.now.utc.iso8601, first_responder_id: @user.id)
            mocked_response_hash = private_update_approval_microservice_response(response: base_resp)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            new_user.delete
            delegatee_user.delete
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
            put :update, params: construct_params(ticket_id: @ticket.display_id, approval_status: 1, remark: 'Approved', id: 1)[:params]
            assert_response(200)
            validate_json_schema(:private_update_approval, JSON.parse(response.body))
          end

          it 'Should render update ticket approval response with chain information when parallel_approvals flag is enabled' do
            allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(private_approval_chain_microservice_response(user: @user), client_output_class))
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
            put :update, params: construct_params(ticket_id: @ticket.display_id, approval_status: 1, remark: 'Approved', id: 1)[:params]
            assert_response(200)
            validate_json_schema(:private_approval_v2, JSON.parse(response.body))
          end
        end
      end
    end
  end
end

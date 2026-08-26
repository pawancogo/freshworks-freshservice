# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../../../components/ticket/spec/helpers/ticket/archival_helper.rb'

module Ticket
  RSpec.describe PirApprovalsController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include ApiUsersTestHelper
    include ::Ticket::TicketsTestHelper
    include ControllerTestHelper
    include Itil::ChangeHelper
    include Itil::ApprovalHelper
    include ::Ticket::ArchivalHelper
    include ServiceBot::ServiceBotHelper
    include WorkspaceHelper
    include BusinessCalendarsHelper
    include Itil::ApprovalsV2MicroserviceHelper
    include Itil::ApprovalsMicroserviceHelper
    include FreshreleaseHelper
    include GroupHelper
    include Itil::RequesterGroupHelper

    let(:auth_header) do
      generate_fr_jwt
    end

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
      { api_approval: params }
    end

    def create_approval(params)
      parameters = { approvable_id: params[:post_incident_report][:id],
                     member_id: params[:member_id], delegatee_id: ((params[:delegatee_id] or User.first.id)), deleted: false,
                     approval_status: ((params[:status] or Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])),
                     approvable_type: ((params[:approvable_type] or 'Helpdesk::PostIncidentReport')), approval_type: ((params[:approval_type] or 1)) }
      FactoryBot.create(:itil_approvals, parameters)
    end

    def create_approval_payload(user_id, approval_type = 2, private_api = true)
      payload = {}
      if private_api then
        payload[:notified_to] = [user_id]
      else
        payload[:approver_id] = user_id
      end
      payload[:approval_type] = approval_type
      payload[:email_content] = Faker::Lorem.paragraph
      payload
    end
    describe 'private api approvals index' do
      before(:each) do
        stub_private_api
        @user = add_test_agent
        @user.make_current
        login_as(@user)
        @agent = add_test_agent
      end

      after(:each) do
        stub_private_api
      end

      context 'Update approval cases' do
        before(:each) do
          allow(controller).to receive(:action_name).and_return('update')
          allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
          allow_any_instance_of(Ticket::PirApprovalsController).to receive(:api_current_user).and_return(@user)
          allow_any_instance_of(Ticket::PirApprovalsController).to receive(:current_user).and_return(@user)
          allow(@controller).to receive(:is_native_mobile?).and_return(false)
          allow(@controller).to receive(:verify_ticket_permission).and_return(true)
          allow(@controller).to receive(:allowed_to_access?).and_return(true)
          GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(private_approval_chain_microservice_response(user: @user), client_output_class))
        end

        def rpc_name
          :UpdateApprovalV2
        end
        def service_name
          :Private
        end
        def client_type
          Approvals::V1::Private::Client
        end

        it 'Should not render update PIR approval response with chain info when parallel_approvals flag is enabled' do
          allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
          allow_any_instance_of(User).to receive(:privilege?).and_return(false)
          put :update, params: construct_params(ticket_id: ticket.display_id, post_incident_report_id: post_incident_report.display_id, approval_status: 1, remark: 'Approved', id: 1)[:params]
          assert_response(403)
        end

        it 'Should render update PIR approval response with chain info when parallel_approvals flag is enabled' do
          allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
          allow_any_instance_of(User).to receive(:privilege?).and_return(true)
          put :update, params: construct_params(ticket_id: ticket.display_id, post_incident_report_id: post_incident_report.display_id, approval_status: 1, remark: 'Approved', id: 1)[:params]
          assert_response(200)
        end

        it 'Should allow update when user has review_post_incident_report privilege' do
          allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
          allow(@user).to receive(:privilege?) do |privilege|
            case privilege
            when :review_post_incident_report
              true
            else
              true
            end
          end
          put :update, params: construct_params(ticket_id: ticket.display_id, post_incident_report_id: post_incident_report.display_id, approval_status: 1, remark: 'Approved', id: 1)[:params]
          assert_response(200)
        end

        it 'Should allow update when user has only review_post_incident_report (without create or manage PIR)' do
          allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
          allow(@user).to receive(:privilege?) do |privilege|
            case privilege
            when :review_post_incident_report
              true
            when :create_post_incident_report, :manage_post_incident_report
              false
            else
              true
            end
          end
          put :update, params: construct_params(ticket_id: ticket.display_id, post_incident_report_id: post_incident_report.display_id, approval_status: 1, remark: 'Approved', id: 1)[:params]
          assert_response(200)
        end

        it 'Should return 403 when user does not have review_post_incident_report privilege' do
          allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
          allow(@user).to receive(:privilege?) do |privilege|
            case privilege
            when :review_post_incident_report
              false
            else
              true
            end
          end
          put :update, params: construct_params(ticket_id: ticket.display_id, post_incident_report_id: post_incident_report.display_id, approval_status: 1, remark: 'Approved', id: 1)[:params]
          assert_response(403)
        end

        it 'Should throw 404 when PIR id is not valid' do
          allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
          allow_any_instance_of(User).to receive(:privilege?).and_return(true)
          # Stub fetch_parent_object to return nil (simulating invalid PIR id)
          allow(@controller).to receive(:fetch_parent_object).and_return(nil)
          put :update, params: construct_params(ticket_id: ticket.display_id, post_incident_report_id: post_incident_report.id, approval_status: 1, remark: 'Approved', id: 1)[:params]
          assert_response(404)
        end

        it 'Should not render update PIR approval response with chain info when parallel_approvals flag is disabled' do
          allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(false)
          allow_any_instance_of(User).to receive(:privilege?).and_return(false)
          put :update, params: construct_params(ticket_id: ticket.display_id, post_incident_report_id: post_incident_report.display_id, approval_status: 1, remark: 'Approved', id: 1)[:params]
          assert_response(403)
        end

        it 'Should render update PIR approval response with chain info when parallel_approvals flag is disabled' do
          allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(false)
          allow_any_instance_of(User).to receive(:privilege?).and_return(true)
          put :update, params: construct_params(ticket_id: ticket.display_id, post_incident_report_id: post_incident_report.display_id, approval_status: 1, remark: 'Approved', id: 1)[:params]
          assert_response(200)
        end
      end

      context 'Cancel approval cases' do
        before(:each) do
          allow(controller).to receive(:action_name).and_return('cancel')
          allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
          allow_any_instance_of(Ticket::PirApprovalsController).to receive(:current_user).and_return(@user)
          allow_any_instance_of(Ticket::PirApprovalsController).to receive(:api_current_user).and_return(@user)
          allow(@controller).to receive(:view_ticket_permission?).and_return(true)
          allow(@controller).to receive(:allowed_to_access?).and_return(true)
          allow(@controller).to receive(:is_native_mobile?).and_return(false)
          allow(@controller).to receive(:verify_ticket_permission).and_return(true)
          allow(@controller).to receive(:verify_pir_permission).and_return(true)
          allow(@controller).to receive(:can_access_parent?).and_return(true)
          GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(private_approval_chain_microservice_response(user: @user), client_output_class))
        end

        def rpc_name
          :CancelApprovalV2
        end
        def service_name
          :Private
        end
        def client_type
          Approvals::V1::Private::Client
        end

        it 'Should render cancel PIR approval response when parallel_approvals flag is enabled' do
          allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
          allow_any_instance_of(User).to receive(:privilege?).and_return(false)
          put :cancel, params: construct_params(ticket_id: ticket.display_id, post_incident_report_id: post_incident_report.display_id, approval_status: 1, remark: 'Approved', id: 1)[:params]
          assert_response(403)
        end

        it 'Should render cancel PIR approval response when parallel_approvals flag is enabled' do
          allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
          allow_any_instance_of(User).to receive(:privilege?).and_return(true)
          put :cancel, params: construct_params(ticket_id: ticket.display_id, post_incident_report_id: post_incident_report.display_id, approval_status: 1, remark: 'Approved', id: 1)[:params]
          assert_response(200)
        end

        it 'Should render cancel PIR approval response when parallel_approvals flag is disabled' do
          allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(false)
          allow_any_instance_of(User).to receive(:privilege?).and_return(false)
          put :cancel, params: construct_params(ticket_id: ticket.display_id, post_incident_report_id: post_incident_report.display_id, approval_status: 1, remark: 'Approved', id: 1)[:params]
          assert_response(403)
        end

        it 'Should render cancel PIR approval response when parallel_approvals flag is disabled' do
          allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(false)
          allow_any_instance_of(User).to receive(:privilege?).and_return(true)
          put :cancel, params: construct_params(ticket_id: ticket.display_id, post_incident_report_id: post_incident_report.display_id, approval_status: 1, remark: 'Approved', id: 1)[:params]
          assert_response(200)
        end

        it 'Should return 403 when user does not have manage_post_incident_report privilege for cancel' do
          allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
          allow(@user).to receive(:privilege?) do |privilege|
            case privilege
            when :manage_post_incident_report
              false
            else
              true
            end
          end
          put :cancel, params: construct_params(ticket_id: ticket.display_id, post_incident_report_id: post_incident_report.display_id, approval_status: 1, remark: 'Approved', id: 1)[:params]
          assert_response(403)
        end

        it 'Should return 403 when user has only review_post_incident_report (without create or manage PIR) for cancel' do
          allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
          allow(@user).to receive(:privilege?) do |privilege|
            case privilege
            when :review_post_incident_report
              true
            when :create_post_incident_report, :manage_post_incident_report
              false
            else
              true
            end
          end
          allow(@controller).to receive(:verify_ticket_permission).and_return(true)
          put :cancel, params: construct_params(ticket_id: ticket.display_id, post_incident_report_id: post_incident_report.display_id, approval_status: 1, remark: 'Approved', id: 1)[:params]
          assert_response(403)
        end
      end

      context 'Resend approval cases' do
        before(:each) do
          allow(controller).to receive(:action_name).and_return('cancel')
          allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
          allow_any_instance_of(Ticket::PirApprovalsController).to receive(:current_user).and_return(@user)
          allow_any_instance_of(Ticket::PirApprovalsController).to receive(:api_current_user).and_return(@user)
          allow(@controller).to receive(:view_ticket_permission?).and_return(true)
          allow(@controller).to receive(:allowed_to_access?).and_return(true)
          allow(@controller).to receive(:is_native_mobile?).and_return(false)
          allow(@controller).to receive(:verify_ticket_permission).and_return(true)
          allow(@controller).to receive(:verify_pir_permission).and_return(true)
          allow(@controller).to receive(:can_access_parent?).and_return(true)
          GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(private_approval_chain_microservice_response(user: @user), client_output_class))
        end

        def rpc_name
          :CancelApprovalV2
        end
        def service_name
          :Private
        end
        def client_type
          Approvals::V1::Private::Client
        end

        it 'Should render resend PIR approval response when parallel_approvals flag is enabled' do
          allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
          allow_any_instance_of(User).to receive(:privilege?).and_return(false)
          put :resend, params: construct_params(ticket_id: ticket.display_id, post_incident_report_id: post_incident_report.display_id, approval_status: 1, remark: 'Approved', id: 1)[:params]
          assert_response(403)
        end

        it 'Should return 403 when user has only review_post_incident_report (without create or manage PIR) for resend' do
          allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
          allow(@user).to receive(:privilege?) do |privilege|
            case privilege
            when :review_post_incident_report
              true
            when :create_post_incident_report, :manage_post_incident_report
              false
            else
              true
            end
          end
          allow(@controller).to receive(:verify_ticket_permission).and_return(true)
          put :resend, params: construct_params(ticket_id: ticket.display_id, post_incident_report_id: post_incident_report.display_id, approval_status: 1, remark: 'Approved', id: 1)[:params]
          assert_response(403)
        end

        it 'Should not render resend PIR public approval response when parallel_approvals flag is enabled' do
          allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
          allow_any_instance_of(User).to receive(:privilege?).and_return(true)
          allow(@controller).to receive(:private_api?).and_return(false)
          res = Faraday::Response.new(status: 200, body: private_cancel_approval_microservice_response(user: @user).merge(
                    approval: private_cancel_approval_microservice_response(user: @user)[:approval].merge(postincidentreport_id: post_incident_report.display_id)))
          allow_any_instance_of(::Approval::ApprovalActionService).to receive(:call).and_return(double(response: { approval: res.body[:approval] }, success?: true, code: 200))
          put :resend, params: construct_params(ticket_id: ticket.display_id, post_incident_report_id: post_incident_report.display_id, approval_status: 1, remark: 'Approved', id: 1)[:params]
          assert_response(200)
        end

        it 'Should render resend PIR private approval response when parallel_approvals flag is enabled' do
          allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
          allow_any_instance_of(User).to receive(:privilege?).and_return(true)
          allow(@controller).to receive(:private_api?).and_return(true)
          res = Faraday::Response.new(status: 200, body: private_cancel_approval_microservice_response(user: @user).merge(
                    approval: private_cancel_approval_microservice_response(user: @user)[:approval].merge(postincidentreport_id: post_incident_report.display_id)))
          allow_any_instance_of(::Approval::ApprovalActionService).to receive(:call).and_return(double(response: { approval: res.body[:approval] }, success?: true, code: 200))
          put :resend, params: construct_params(ticket_id: ticket.display_id, post_incident_report_id: post_incident_report.display_id, approval_status: 1, remark: 'Approved', id: 1)[:params]
          assert_response(200)
        end

        it 'Should render resend PIR private approval response when parallel_approvals flag is disabled' do
          allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(false)
          allow_any_instance_of(User).to receive(:privilege?).and_return(true)
          allow(@controller).to receive(:private_api?).and_return(true)
          res = Faraday::Response.new(status: 200, body: private_cancel_approval_microservice_response(user: @user).merge(
            approval: private_cancel_approval_microservice_response(user: @user)[:approval].merge(postincidentreport_id: post_incident_report.display_id)))
          allow_any_instance_of(::Approval::ApprovalActionService).to receive(:call).and_return(double(response: { approval: res.body[:approval] }, success?: true, code: 200))
          put :resend, params: construct_params(ticket_id: ticket.display_id, post_incident_report_id: post_incident_report.display_id, approval_status: 1, remark: 'Approved', id: 1)[:params]
          assert_response(200)
        end

        it 'Should render resend PIR approval response when parallel_approvals flag is disabled' do
          allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(false)
          allow_any_instance_of(User).to receive(:privilege?).and_return(false)
          put :resend, params: construct_params(ticket_id: ticket.display_id, post_incident_report_id: post_incident_report.display_id, approval_status: 1, remark: 'Approved', id: 1)[:params]
          assert_response(403)
        end
      end

      context 'ACL: PIR-Ticket association validation' do
        before(:each) do
          stub_private_api
          @user = add_test_agent
          allow(@controller).to receive(:verify_ticket_permission).and_return(true)
          allow(@controller).to receive(:allowed_to_access?).and_return(true)
          # Common stubs for all tests in this context
          allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
          allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
          allow_any_instance_of(Ticket::PirApprovalsController).to receive(:api_current_user).and_return(@user)
          allow_any_instance_of(Ticket::PirApprovalsController).to receive(:current_user).and_return(@user)
          allow_any_instance_of(User).to receive(:privilege?).and_return(true)
          allow(@controller).to receive(:is_native_mobile?).and_return(false)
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

        context 'Update approval' do
          before(:each) do
            allow(controller).to receive(:action_name).and_return('update')
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(private_approval_chain_microservice_response(user: @user), client_output_class))
          end

          def rpc_name
            :UpdateApprovalV2
          end
          def service_name
            :Private
          end
          def client_type
            Approvals::V1::Private::Client
          end

          it 'allows access when PIR belongs to the ticket in URL' do
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:verify_pir_permission).and_return(true)
            allow(@controller).to receive(:can_access_parent?).and_return(true)
            put :update, params: construct_params(ticket_id: ticket_a.display_id, post_incident_report_id: pir_a.display_id, approval_status: 1, remark: 'Approved', id: 1)[:params]
            assert_response(200)
          end

          it 'returns 404 when PIR does not belong to the ticket in URL' do
            # Stub fetch_parent_object to return nil (simulating PIR not belonging to ticket)
            allow(@controller).to receive(:fetch_parent_object).and_return(nil)
            put :update, params: construct_params(ticket_id: ticket_a.display_id, post_incident_report_id: pir_b.display_id, approval_status: 1, remark: 'Approved', id: 1)[:params]
            assert_response(404)
          end

          it 'returns 403 when user does not have permission to access PIR' do
            allow(@controller).to receive(:can_access_parent?).and_return(false)
            allow(@controller).to receive(:fetch_parent_object).and_return(double('pir'))
            put :update, params: construct_params(ticket_id: ticket_a.display_id, post_incident_report_id: pir_a.display_id, approval_status: 1, remark: 'Approved', id: 1)[:params]
            assert_response(403)
          end
        end

        context 'Cancel approval' do
          before(:each) do
            allow(controller).to receive(:action_name).and_return('cancel')
            allow(@controller).to receive(:view_ticket_permission?).and_return(true)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(private_approval_chain_microservice_response(user: @user), client_output_class))
          end

          def rpc_name
            :CancelApprovalV2
          end
          def service_name
            :Private
          end
          def client_type
            Approvals::V1::Private::Client
          end

          it 'allows access when PIR belongs to the ticket in URL' do
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:verify_pir_permission).and_return(true)
            allow(@controller).to receive(:can_access_parent?).and_return(true)
            put :cancel, params: construct_params(ticket_id: ticket_a.display_id, post_incident_report_id: pir_a.display_id, approval_status: 1, remark: 'Approved', id: 1)[:params]
            assert_response(200)
          end

          it 'returns 404 when PIR does not belong to the ticket in URL' do
            # Stub fetch_parent_object to return nil (simulating PIR not belonging to ticket)
            allow(@controller).to receive(:fetch_parent_object).and_return(nil)
            put :cancel, params: construct_params(ticket_id: ticket_a.display_id, post_incident_report_id: pir_b.display_id, approval_status: 1, remark: 'Approved', id: 1)[:params]
            assert_response(404)
          end

          it 'returns 403 when user does not have permission to access PIR' do
            allow(@controller).to receive(:can_access_parent?).and_return(false)
            allow(@controller).to receive(:fetch_parent_object).and_return(double('pir'))
            put :cancel, params: construct_params(ticket_id: ticket_a.display_id, post_incident_report_id: pir_a.display_id, approval_status: 1, remark: 'Approved', id: 1)[:params]
            assert_response(403)
          end
        end

        context 'Resend approval' do
          before(:each) do
            allow(controller).to receive(:action_name).and_return('cancel')
            allow(@controller).to receive(:view_ticket_permission?).and_return(true)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(private_approval_chain_microservice_response(user: @user), client_output_class))
          end

          def rpc_name
            :CancelApprovalV2
          end
          def service_name
            :Private
          end
          def client_type
            Approvals::V1::Private::Client
          end

          it 'allows access when PIR belongs to the ticket in URL' do
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:verify_pir_permission).and_return(true)
            allow(@controller).to receive(:can_access_parent?).and_return(true)
            res = Faraday::Response.new(status: 200, body: private_cancel_approval_microservice_response(user: @user).merge(
                      approval: private_cancel_approval_microservice_response(user: @user)[:approval].merge(postincidentreport_id: pir_a.display_id)))
            allow_any_instance_of(::Approval::ApprovalActionService).to receive(:call).and_return(double(response: { approval: res.body[:approval] }, success?: true, code: 200))
            put :resend, params: construct_params(ticket_id: ticket_a.display_id, post_incident_report_id: pir_a.display_id, approval_status: 1, remark: 'Approved', id: 1)[:params]
            assert_response(200)
          end

          it 'returns 404 when PIR does not belong to the ticket in URL' do
            # Stub fetch_parent_object to return nil (simulating PIR not belonging to ticket)
            allow(@controller).to receive(:fetch_parent_object).and_return(nil)
            put :resend, params: construct_params(ticket_id: ticket_a.display_id, post_incident_report_id: pir_b.display_id, approval_status: 1, remark: 'Approved', id: 1)[:params]
            assert_response(404)
          end

          it 'returns 403 when user does not have permission to access PIR' do
            allow(@controller).to receive(:can_access_parent?).and_return(false)
            allow(@controller).to receive(:fetch_parent_object).and_return(double('pir'))
            put :resend, params: construct_params(ticket_id: ticket_a.display_id, post_incident_report_id: pir_a.display_id, approval_status: 1, remark: 'Approved', id: 1)[:params]
            assert_response(403)
          end

          it 'returns 404 when ticket does not exist (covers fetch_parent_object line 10)' do
            # Stub fetch_parent_object to return nil (simulating ticket not found)
            allow(@controller).to receive(:fetch_parent_object).and_return(nil)
            put :resend, params: construct_params(ticket_id: 999999, post_incident_report_id: pir_a.display_id, approval_status: 1, remark: 'Approved', id: 1)[:params]
            assert_response(404)
          end
        end

        # Lightweight context for coverage tests - no database setup needed
        context 'Branch coverage tests' do
          before(:each) do
            @user = add_test_agent
            allow(@controller).to receive(:api_current_user).and_return(@user)
            allow(@controller).to receive(:params).and_return({})
          end

          it 'returns false in can_access_parent? when ticket does not exist (covers line 25)' do
            allow(@controller).to receive(:fetch_parent_ticket)
            @controller.instance_variable_set(:@parent_ticket, nil)
            result = @controller.send(:can_access_parent?)
            expect(result).to eq(false)
          end

          it 'covers verify_pir_permission when should_throw_error is true and user lacks privilege (covers line 32)' do
            allow(@controller).to receive(:pir_priv_check_req?).and_return(true)
            allow(@controller).to receive(:can_manage_pir?).and_return(false)
            expect(@controller).to receive(:render_request_error).with(:access_denied, 403)
            result = @controller.send(:verify_pir_permission, @user, true)
            expect(result).to eq(false)
          end

          it 'returns nil in fetch_parent_object when ticket does not exist (covers line 10)' do
            allow(@controller).to receive(:current_account).and_return(@account)
            allow(@account.tickets).to receive(:find_by).and_return(nil)
            allow(@controller).to receive(:params).and_return({ ticket_id: 999999, post_incident_report_id: 1 })
            result = @controller.send(:fetch_parent_object)
            expect(result).to be_nil
          end

          it 'returns nil in fetch_parent_object when PIR display_id does not match (covers line 14)' do
            Current::MajorIncident.mim_event!
            test_ticket = create_ticket(ticket_type: (TicketConstants::MAJOR_INCIDENT))
            FactoryBot.create(:post_incident_report, ticket_id: test_ticket.id, updated_by: @user.id, workspace_id: test_ticket.workspace_id)
            allow(@controller).to receive(:current_account).and_return(@account)
            allow(@account.tickets).to receive(:find_by).and_return(test_ticket)
            allow(@controller).to receive(:params).and_return({ ticket_id: test_ticket.display_id, post_incident_report_id: 999999 })
            result = @controller.send(:fetch_parent_object)
            expect(result).to be_nil
          end
        end
      end
    end
  end
end

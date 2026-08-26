# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../../components/ticket/spec/helpers/ticket/archival_helper.rb'

module Itil
  RSpec.describe ApiApprovalsController, type: :controller, v2_controller: true do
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
    end

    before(:each) do
      @agent.make_current
      @request.headers['run-as-user'] = @agent.email
      @request.env['HTTP_ACCEPT'] = 'application/json'
    end

    def wrap_cname(params)
      { api_approval: params }
    end

    def create_approval(params)
      parameters = { approvable_id: if params[:approvable_type].eql?("Itil::Change") then
                                      params[:approvable_id] or create_change.id
                                    else
                                      params[:approvable_id] or create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST)).id
                                    end,
                     member_id: params[:member_id], delegatee_id: ((params[:delegatee_id] or User.first.id)), deleted: false, approval_status: ((params[:status] or Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])), approvable_type: ((params[:approvable_type] or "Helpdesk::Ticket")), approval_type: ((params[:approval_type] or 1)) }
      FactoryBot.create(:itil_approvals, parameters)
    end

    # describe 'Archived tickets - ' do
    #   before(:each) do
    #     @ticket = create_ticket({ticket_type: 'Service Request', status: ::Ticket::TicketField::TicketStatus::CLOSED})
    #     user = add_test_agent
    #     @approval = create_approval(approvable_id: @ticket.id, member_id: user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone))
    #   end
    #   it 'Should get approvals for archived ticket via public api' do
    #     stub_public_api
    #     # Sidekiq::Testing.inline! do
    #       stub_archived_lego_record(@ticket.id)
    #       args = controller_params(ticket_id: @ticket.display_id, type: 'ticket')
    #       get :index, params: args[:params]
    #       result = JSON.parse(response.body)
    #       expect(result['approvals'].count).to be_eql(1)
    #       expect(result['approvals'][0]['id']).to be_eql(@approval.id)
    #     # end
    #   end

    #   it 'should get approvals for archived ticket through private api' do
    #     stub_private_api
    #     # Sidekiq::Testing.inline! do
    #       stub_archived_lego_record(@ticket.id)
    #       args = controller_params({ticket_id: @ticket.display_id, type: 'ticket'})
    #       get :index, params: args[:params]
    #       expect(response).to be_successful
    #       result = JSON.parse(response.body)
    #       expect(result['approvals'].count).to be_eql(1)
    #       expect(result['approvals'][0]['id']).to be_eql(@approval.id)
    #     # end
    #   ensure
    #     stub_public_api
    #   end
    # end

    it 'should resend approvals' do
      stub_private_api
      @request.headers['Authorization'] = "Token #{auth_header}"
      response_hsh = {'subject' => Faker::Lorem.characters(number: 10), 'content' => Faker::Lorem.characters(number: 20), 'dynamic_placeholder' => '{{include_attachments}}'}
      allow_any_instance_of(Itil::ApiApprovalsController).to receive(:load_approval_content).and_return(response_hsh)
      test_tkt = create_ticket({ticket_type: 'Service Request'})
      requested_approval = create_service_request_approval({ approvable: test_tkt, member_id: @agent.id })
      args = controller_params({id: requested_approval.id, ticket_id: test_tkt.display_id, type: 'helpdesk_tickets'})
      put :resend, params: args[:params]
      expect(response).to be_successful
      allow_any_instance_of(Itil::ApiApprovalsController).to receive(:load_approval_content).and_return({})
      put :resend, params: args[:params]
      expect(response).to be_successful
    ensure
      stub_public_api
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
        login_as(@user)
        @agent = add_test_agent

        @ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
      end

      after(:each) do
        stub_public_api
      end

      it 'for mobile with permission to list all approvals' do
        approval = create_approval(approvable_id: @ticket.id, member_id: @user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        approval2 = create_approval(approvable_id: @ticket.id, member_id: @user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        allow(@controller).to receive(:is_native_mobile?).and_return(true)
        allow(@controller).to receive(:user_can_view_approval_list?).and_return(true)
        get(:index, params: controller_params(ticket_id: @ticket.display_id, type: 'helpdesk_tickets')[:params])
        result = JSON.parse(response.body)
        expect(result['approvals'][0]['id']).to eq(approval.id)
        expect(result['approvals'][1]['id']).to eq(approval2.id)
        expect(response.status).to eq(200)
      end

      it 'for mobile with current user not in approval list' do
        allow(@controller).to receive(:is_native_mobile?).and_return(true)
        create_approval(approvable_id: @ticket.id, member_id: @agent.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        get(:index, params: controller_params(ticket_id: @ticket.display_id, type: 'helpdesk_tickets')[:params])
        result = JSON.parse(response.body)
        expect(result['code']).to eq('access_denied')
        expect(response.status).to eq(403)
      end

      it 'when the request is not from mobile and current user has verify_ticket_permission' do
        approval = create_approval(approvable_id: @ticket.id, member_id: @user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        allow(@controller).to receive(:is_native_mobile?).and_return(false)
        allow(@controller).to receive(:verify_ticket_permission).and_return(true)
        allow(@controller).to receive(:allowed_to_access?).and_return(true)
        get(:index, params: controller_params(ticket_id: @ticket.display_id, type: 'helpdesk_tickets')[:params])
        result = JSON.parse(response.body)
        expect(result['approvals'][0]['id']).to eq(approval.id)
        expect(response.status).to eq(200)
      end

      it 'when the request is not from mobile and current user has no verify_ticket_permission' do
        create_approval(approvable_id: @ticket.id, member_id: @user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        allow(@controller).to receive(:is_native_mobile?).and_return(false)
        allow(@controller).to receive(:verify_ticket_permission).and_return(false)
        get(:index, params: controller_params(ticket_id: @ticket.display_id, type: 'helpdesk_tickets')[:params])
        result = JSON.parse(response.body)
        expect(response.status).to eq(403)
        expect(result['code']).to eq('access_denied')
      end

      it 'query approval' do
        primary_workspace = Workspace.primary_workspace
        test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_tickets manage_tickets])
        ws_info = {
          workspace_info: [
            { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] },
            { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
          ]
        }
        agent = add_test_esm_agent(@account, ws_info)
        log_in(agent)
        allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
        approval = create_approval(approvable_id: @ticket.id, member_id: @user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], type: 1)
        get(:query_approval, params: controller_params(ticket_id: @ticket.display_id, type: 'helpdesk_tickets', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)[:params])
        assert_response(200)
        result = JSON.parse(response.body)
        expect(result['approval']['id']).to eq(approval.id)
      end
    end

    it "public api approvals index" do
      begin
        (stub_public_api
        user = add_test_agent
        agent = add_test_agent

        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        create_approval(approvable_id: ticket.id, member_id: user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        create_approval(approvable_id: ticket.id, member_id: agent.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        get(:index, controller_params(ticket_id: ticket.display_id, type: "helpdesk_tickets"))
        assert_response(200))
      ensure
        (user&.destroy
        agent&.destroy
        ticket&.destroy)
      end
    end
    it "public api approvals index for deleted ticket" do
      begin
        (stub_public_api
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        ticket.deleted = true
        ticket.save
        get(:index, controller_params(ticket_id: ticket.display_id, type: "helpdesk_tickets"))
        assert_response(200))
      ensure
        ticket&.destroy
      end
    end
    it "public api approvals index for delegatee without ticket access" do
      begin
        (stub_public_api
        user = add_test_agent(nil, role: 13)
        change_current_user_and_deny_ticket_permission(user)

        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        create_multi_approvals(user, ticket)
        get(:index, controller_params(ticket_id: ticket.display_id, type: "helpdesk_tickets"))
        assert_response(200)
        expect(1).to(eq(JSON.parse(response.body)["approvals"].size)))
      ensure
        user&.destroy
        ticket&.destroy
      end
    end

    def change_current_user_and_deny_ticket_permission(user)
      allow_any_instance_of(Itil::ApiApprovalsController).to receive(:current_user).and_return(user)
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(false)
    end
    it "public api approvals show" do
      begin
        (stub_public_api
        user = add_test_agent
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        approval = create_approval(approvable_id: ticket.id, member_id: user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        get(:show, controller_params(ticket_id: ticket.display_id, id: approval.id))
        assert_response(200))
      ensure
        (user&.destroy
        ticket&.destroy
        approval&.destroy)
      end
    end
    it "public api approvals show" do
      begin
        (stub_public_api
        user = add_test_agent
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        approval = create_approval(approvable_id: ticket.id, member_id: user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        get(:show, controller_params(ticket_id: ticket.display_id, id: approval.id))
        assert_response(200))
      ensure
        (user&.destroy
        ticket&.destroy
        approval&.destroy)
      end
    end
    it "public api approvals show with user without permission" do
      begin
        (stub_public_api
        user = add_test_agent
        change_current_user_and_deny_ticket_permission(user)
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        approval = create_approval(approvable_id: ticket.id, member_id: @account.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        get(:show, controller_params(ticket_id: ticket.display_id, id: approval.id))
        assert_response(403))
      ensure
        user&.destroy
        ticket&.destroy
        approval&.destroy

      end
    end
    it "public api approvals show delegatee without ticket access" do
      begin
        (stub_public_api
        user = add_test_agent
        change_current_user_and_deny_ticket_permission(user)
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        approval = create_approval(approvable_id: ticket.id, member_id: @account.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        get(:show, controller_params(ticket_id: ticket.display_id, id: approval.id))
        assert_response(403))
      ensure
        user&.destroy
        ticket&.destroy
        approval&.destroy

      end
    end
    it "public api approvals show for deleted ticket" do
      begin
        (stub_public_api
        user = add_test_agent(nil, user_role: 2)
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        ticket.deleted = true
        ticket.save
        approval = create_approval(approvable_id: ticket.id, member_id: user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        get(:show, controller_params(ticket_id: ticket.display_id, id: approval.id))
        assert_response(200))
      ensure
        (user&.destroy
        ticket&.destroy
        approval&.destroy)
      end
    end

    it 'approvals cancel' do
      stub_private_api
      user = add_test_agent
      ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
      approval = create_approval(approvable_id: ticket.id, member_id: user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approval_type: 3)
      put(:cancel, controller_params(id: approval.id, ticket_id: ticket.display_id, type: "helpdesk_tickets"))
      assert_response(200)
      actual_res = JSON.parse(response.body)
      resp = Itil::ApprovalBlueprint.render_as_hash(approval.reload, view: :private_index, root: :approval, meta: ({ approval_status: approval.approvable.approval_status }))
      resp[:approval][:updated_at] = resp[:approval][:updated_at].try(:utc)
      resp[:approval][:status][:name] = resp[:approval][:status][:name].to_s
      expect(resp.with_indifferent_access).to(eq(actual_res))
    end
    it 'should able to cancel approval when cancel_approval_privilage is added to user when created by others' do
      stub_private_api
      user = add_test_agent
      ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
      approval = create_approval(approvable_id: ticket.id, member_id: user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approval_type: 3)
      role_with_cancel_approval_privilege = create_role({ name: "role_#{SecureRandom.hex(6)}", privilege_list: %w(manage_tickets cancel_ticket_approvals edit_ticket_properties) })
      priv_agent = add_test_agent(@account, role: role_with_cancel_approval_privilege.id)
      login_as(priv_agent)
      put :cancel, params: construct_params(id: approval.id, ticket_id: ticket.display_id, type: 'helpdesk_tickets')[:params]
      assert_response(200)
      actual_res = JSON.parse(response.body)
      resp = Itil::ApprovalBlueprint.render_as_hash(approval.reload, view: :private_index, root: :approval, meta: ({ approval_status: approval.approvable.approval_status }))
      resp[:approval][:updated_at] = resp[:approval][:updated_at].try(:utc)
      resp[:approval][:status][:name] = resp[:approval][:status][:name].to_s
      expect(resp.with_indifferent_access).to(eq(actual_res))
    end
    it 'should able to cancel approval when cancel_approval_privilage is added to agent with privileges for non-IT workspace' do
      stub_private_api
      non_it_ws = create_workspace({ primary: false, template_type: Workspace::TEMPLATE_TYPE[:hr] })
      non_it_ws.make_current
      user = add_test_agent
      ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST), workspace_id: non_it_ws.display_id)
      approval = create_approval(approvable_id: ticket.id, member_id: user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approval_type: 3)
      role_with_cancel_approval_privilege = create_role({ name: "role_#{SecureRandom.hex(6)}", privilege_list: %w(manage_tickets cancel_ticket_approvals edit_ticket_properties) })
      priv_agent = add_test_agent(@account, { user_roles_attributes: [{role_id: role_with_cancel_approval_privilege.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}], license_type: Agent.license_types['it_agent'], role: role_with_cancel_approval_privilege.id })
      login_as(priv_agent)
      put :cancel, params: construct_params(id: approval.id, ticket_id: ticket.display_id, type: 'helpdesk_tickets')[:params]
      assert_response(200)
      actual_res = JSON.parse(response.body)
      resp = Itil::ApprovalBlueprint.render_as_hash(approval.reload, view: :private_index, root: :approval, meta: ({ approval_status: approval.approvable.approval_status }))
      resp[:approval][:updated_at] = resp[:approval][:updated_at].try(:utc)
      resp[:approval][:status][:name] = resp[:approval][:status][:name].to_s
      expect(resp.with_indifferent_access).to(eq(actual_res))
    end
    it 'should not able to cancel approval when cancel_approval_privilage is not added to user' do
      user = add_test_agent
      ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
      approval = create_approval(approvable_id: ticket.id, member_id: user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approval_type: 3)
      role_with_cancel_approval_privilege = create_role({ name: "role_#{SecureRandom.hex(6)}", privilege_list: %w(manage_tickets edit_ticket_properties) })
      priv_agent = add_test_agent(@account, role: role_with_cancel_approval_privilege.id)
      login_as(priv_agent)
      put :cancel, params: construct_params(id: approval.id, ticket_id: ticket.display_id, type: 'helpdesk_tickets')[:params]
      assert_response(403)
    end
    it 'should not able to cancel approval when cancel_approval_privilage is not added to user to public api' do
      user = add_test_agent
      ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
      approval = create_approval(approvable_id: ticket.id, member_id: user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approval_type: 3)
      role_with_cancel_approval_privilege = create_role({ name: "role_#{SecureRandom.hex(6)}", privilege_list: %w(manage_tickets edit_ticket_properties) })
      priv_agent = add_test_agent(@account, role: role_with_cancel_approval_privilege.id)
      login_as(priv_agent)
      put :update, params: construct_params(id: approval.id, ticket_id: ticket.display_id, approval_status: ({ id: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled] }))[:params]
      assert_response(403)
    end
    it "public api approvals update with cancelled status" do
      begin
        (stub_public_api
        user = add_test_agent
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        approval = create_approval(approvable_id: ticket.id, member_id: user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approval_type: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:majority])
        put(:update, construct_params(id: approval.id, ticket_id: ticket.display_id, approval_status: ({ id: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled] })))
        assert_response(200))
      ensure
        (user&.destroy
        ticket&.destroy
        approval&.destroy)
      end
    end
    it "public api approvals update with approval already cancelled" do
      begin
        (stub_public_api
        user = add_test_agent
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        approval = create_approval(approvable_id: ticket.id, member_id: user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled], approval_type: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:majority])
        put(:update, construct_params(id: approval.id, ticket_id: ticket.display_id, approval_status: ({ id: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled] })))
        assert_response(400))
      ensure
        (user&.destroy
        ticket&.destroy
        approval&.destroy)
      end
    end
    it "public api approvals update with cancelled status for user without ticket access" do
      begin
        (stub_public_api
        user = add_test_agent
        change_current_user_and_deny_ticket_permission(user)
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        approval = create_approval(approvable_id: ticket.id, member_id: user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approval_type: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:majority])
        put(:update, construct_params(id: approval.id, ticket_id: ticket.display_id, approval_status: ({ id: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled] })))
        assert_response(403))
      ensure
        user&.destroy
        ticket&.destroy
        approval&.destroy

      end
    end
    it "public api approvals update without cancelled status" do
      begin
        (stub_public_api
        user = add_test_agent
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        approval = create_approval(approvable_id: ticket.id, member_id: user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approval_type: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:majority])
        put(:update, construct_params(id: approval.id, ticket_id: ticket.display_id, approval_status: ({ id: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved] })))
        assert_response(400))
      ensure
        (user&.destroy
        ticket&.destroy
        approval&.destroy)
      end
    end
    it "public api approvals update without cancellation permission" do
      begin
        (stub_public_api
        user = add_test_agent
        stub_related_methods(user)
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        approval = create_approval(approvable_id: ticket.id, member_id: user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approval_type: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:majority])
        put(:update, construct_params(id: approval.id, ticket_id: ticket.display_id, approval_status: ({ id: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled] })))
        assert_response(403))
      ensure
        user&.destroy
        ticket&.destroy
        approval&.destroy

      end
    end
    it "public api approvals update with approval not belonging to ticket" do
      begin
        (stub_public_api
        user = add_test_agent
        ticket1 = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        ticket2 = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        approval = create_approval(approvable_id: ticket1.id, member_id: user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approval_type: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:majority])
        put(:update, construct_params(id: approval.id, ticket_id: ticket2.display_id, approval_status: ({ id: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled] })))
        assert_response(404))
      ensure
        (user&.destroy
        ticket1&.destroy
        ticket2&.destroy
        approval&.destroy)
      end
    end
    it "public api approvals update with issue in cancelling approval" do
      begin
        (stub_public_api
        user = add_test_agent
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        approval = create_approval(approvable_id: ticket.id, member_id: user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approval_type: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:majority])
        allow_any_instance_of(Itil::Approval).to receive(:cancel!).and_return(false)
        put(:update, construct_params(id: approval.id, ticket_id: ticket.display_id, approval_status: ({ id: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled] })))
        assert_response(500))
      ensure
        user&.destroy
        ticket&.destroy
        approval&.destroy
      end
    end
    it "approvals with remark" do
      stub_private_api
      @request.headers['Authorization'] = "Token #{auth_header}"
      logged_in_user = add_test_agent
      ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST), responder_id: logged_in_user.id)
      content = Faker::Lorem.paragraph
      time = Time.zone.at(Time.now.getlocal).iso8601
      user = add_test_agent
      user_id = { delegatee_id: user.id }
      remark_data = [[1, content, time.to_i, user_id]]
      approval = create_approval(approvable_id: ticket.id, member_id: logged_in_user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], type: 2)
      approval.remark = remark_data
      approval.save
      get(:index, controller_params(id: approval.id, ticket_id: ticket.display_id, type: "helpdesk_tickets"))
      assert_response(200)
      result = parse_response(@response.body)
      response_data = result["approvals"][0]["remark"][0]
      expect(response_data.values.class).to(eq(Array))
      expect(1).to(eq(response_data["status"]))
      expect(content).to(eq(response_data["data"]))
      expect(user_id[:delegatee_id]).to(eq(response_data["delegate_id"]))
      expect(user_id[:delegatee_id]).to(eq(response_data['delegatee']['id']))
      expect(user.name).to(eq(response_data['delegatee']['name']))
    end
    it 'approvals with invalid delegate_id in remark' do
      stub_private_api
      @request.headers['Authorization'] = "Token #{auth_header}"
      logged_in_user = add_test_agent
      ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST), responder_id: logged_in_user.id)
      content = Faker::Lorem.paragraph
      time = Time.zone.at(Time.now.getlocal).iso8601
      user_id = { delegatee_id: Account.current.all_users.last.id + 65869 } # Invalid user_id
      remark_data = [[1, content, time.to_i, user_id]]
      approval = create_approval(approvable_id: ticket.id, member_id: logged_in_user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], type: 2)
      approval.remark = remark_data
      approval.save
      get :index, params: controller_params(id: approval.id, ticket_id: ticket.display_id, type: 'helpdesk_tickets')[:params]
      assert_response(200)
      result = parse_response(@response.body)
      response_data = result['approvals'][0]['remark'][0]
      expect(response_data.values.class).to(eq(Array))
      expect(1).to(eq(response_data['status']))
      expect(content).to(eq(response_data['data']))
      expect(user_id[:delegatee_id]).to(eq(response_data['delegate_id']))
      expect(nil).to(eq(response_data['delegatee']))
    end
    it "approvals with invalid remark" do
      logged_in_user = add_test_agent
      ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST), responder_id: logged_in_user.id)
      approval = create_approval(approvable_id: ticket.id, member_id: logged_in_user.id, status: 5, type: 3)
      get(:index, controller_params(id: approval.id, ticket_id: ticket.display_id, type: "helpdesk_tickets"))
      assert_response(200)
      result = parse_response(@response.body)
      expect(result["remark"]).to(be_nil)
    end
    it "approvals cancel false" do
      user = add_test_agent
      ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
      allow_any_instance_of(Itil::Approval).to receive(:cancel!).and_return(false)
      approval = create_approval(approvable_id: ticket.id, member_id: user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
      put(:cancel, controller_params(id: approval.id, ticket_id: ticket.display_id, type: "helpdesk_tickets"))
      assert_response(500)
    end
    it "approvals resend" do
      begin
        (stub_private_api
        user = add_test_agent
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        approval = create_approval(approvable_id: ticket.id, member_id: user.id)
        put(:resend, controller_params(id: approval.id, ticket_id: ticket.display_id, type: "helpdesk_tickets"))
        assert_response(200))
      ensure
        (stub_public_api
        user&.destroy
        ticket&.destroy
        approval&.destroy)
      end
    end
    it "approvals resend false" do
      begin
        (stub_private_api
        user = add_test_agent
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        allow_any_instance_of(Itil::Approval).to receive(:send_reminder).and_return(false)
        approval = create_approval(approvable_id: ticket.id, member_id: user.id)
        put(:resend, controller_params(id: approval.id, ticket_id: ticket.display_id, type: "helpdesk_tickets"))
        assert_response(500))
      ensure
        stub_public_api
        user&.destroy
        ticket&.destroy
        approval&.destroy
      end
    end
    it "public api approvals resend" do
      begin
        (stub_public_api
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        approval = create_approval(approvable_id: ticket.id, member_id: @agent.id)
        put(:resend, controller_params(id: approval.id, ticket_id: ticket.display_id, type: "helpdesk_tickets"))
        assert_response(200))
      ensure
        (ticket&.destroy
        approval&.destroy)
      end
    end
    it "public api approvals resend for user without ticket access" do
      begin
        (stub_public_api
        user = add_test_agent
        allow_any_instance_of(Itil::ApiApprovalsController).to receive(:current_user).and_return(user)
        allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(false)
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        approval = create_approval(approvable_id: ticket.id, member_id: user.id)
        put(:resend, controller_params(id: approval.id, ticket_id: ticket.display_id, type: "helpdesk_tickets"))
        assert_response(403))
      ensure
        user&.destroy
        ticket&.destroy
        approval&.destroy
      end
    end
    it "public api approvals resend with status as approved" do
      begin
        (stub_public_api
        user = add_test_agent
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        approval = create_approval(approvable_id: ticket.id, member_id: user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
        put(:resend, controller_params(id: approval.id, ticket_id: ticket.display_id, type: "helpdesk_tickets"))
        assert_response(400))
      ensure
        (user&.destroy
        ticket&.destroy
        approval&.destroy)
      end
    end
    it "public api approvals resend with approval not belonging to the ticket" do
      begin
        (stub_public_api
        user = add_test_agent
        ticket1 = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        ticket2 = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        approval = create_approval(approvable_id: ticket1.id, member_id: user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
        put(:resend, controller_params(id: approval.id, ticket_id: ticket2.display_id, type: "helpdesk_tickets"))
        assert_response(404))
      ensure
        (user&.destroy
        ticket1&.destroy
        ticket2&.destroy
        approval&.destroy)
      end
    end
    it "public api approvals resend false" do
      begin
        (stub_public_api
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        allow_any_instance_of(Itil::Approval).to receive(:send_reminder).and_return(false)
        approval = create_approval(approvable_id: ticket.id, member_id: @agent.id)
        put(:resend, controller_params(id: approval.id, ticket_id: ticket.display_id, type: "helpdesk_tickets"))
        assert_response(500))
      ensure
        ticket&.destroy
        approval&.destroy
      end
    end

    it 'should thrown 404 if approval is not found' do
      stub_public_api
      ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
      id = Faker::Number.number(digits: 4)
      put(:resend, params: controller_params(id: id, ticket_id: ticket.display_id, type: 'helpdesk_tickets')[:params])
      expect(JSON.parse(response.body)['message']).to eq("There is no record matching the id: #{id}")
      expect(response.status).to eq(404)
    end

    it 'should thrown 403 access denied error' do
      stub_public_api
      user = add_test_agent
      allow(controller).to receive(:current_user).and_return(user)
      expect(controller).to receive(:module_permission?).and_return(false)
      ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
      approval = create_approval(approvable_id: ticket.id, member_id: 1, delegatee_id: 1)
      put(:resend, params: controller_params(id: approval.id, ticket_id: ticket.display_id, type: 'helpdesk_tickets')[:params])
      expect(response.status).to eq(403)
      expect(JSON.parse(response.body)['code']).to eq('access_denied')
    end

    it "approvals create" do
      begin
        (stub_private_api
        user = add_test_agent(nil, user_role: 2)
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        payload = create_approval_payload(user.id)
        post(:create, construct_params({ ticket_id: ticket.display_id, type: "helpdesk_tickets" }, payload))
        assert_response(200))
      ensure
        stub_public_api
      end
    end

    it 'approvals create with invalid workspace_id' do
      begin
        new_workspace = create_workspace({ primary: false, template_type: Workspace::TEMPLATE_TYPE[:it] })
        test_role = create_role(privilege_list: %w[manage_tickets edit_note])
        ws_info = {workspace_info: [{ workspace_id: new_workspace.display_id, observer_of: [], roles: [{ role_id: test_role.id }] }], role: test_role.id}
        test_agent = add_test_esm_agent(@account, ws_info)
        priv = User.current.workspace_privileges.new({user_id: User.current.id, workspace_id: new_workspace.display_id})
        priv.privileges_adv, priv.workspace_id, priv.leader = test_agent.workspace_privileges.last.privileges_adv, new_workspace.display_id, true
        priv.save!(validate: false)
        User.current.clear_workspace_privileges_from_cache
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST), workspace_id: new_workspace.display_id)
        user = add_test_agent(nil, user_role: 2)
        payload = create_approval_payload(user.id)
        stub_private_api
        post(:create, params: construct_params({ ticket_id: ticket.display_id, type: 'helpdesk_tickets' }, payload)[:params])
        assert_response(403)
      ensure
        stub_public_api
      end
    end

    it 'approvals create with valid workspace_id' do
      begin
        allow_any_instance_of(Account).to receive(:er_rbac_fid_read_api?).and_return(false)
        new_workspace = create_workspace({ primary: false, template_type: Workspace::TEMPLATE_TYPE[:it] })
        test_role = create_role(privilege_list: %w[manage_tickets edit_ticket_properties])
        ws_info = {workspace_info: [{ workspace_id: new_workspace.display_id, observer_of: [], roles: [{ role_id: test_role.id }] }], role: test_role.id}
        test_agent = add_test_esm_agent(@account, ws_info)
        source_wp = test_agent.workspace_privileges.find_by!(workspace_id: new_workspace.display_id)
        agent_wp = @agent.workspace_privileges.find_or_initialize_by(workspace_id: new_workspace.display_id)
        merged_adv = source_wp.privileges_adv.deep_dup.transform_keys(&:to_sym)
        @agent.workspace_privileges.reload.each do |pwp|
          next if pwp.workspace_id == new_workspace.display_id
          next if pwp.privileges_adv.blank?
          pwp.privileges_adv.each do |k, v|
            ks = k.to_sym
            merged_adv[ks] = merged_adv.key?(ks) ? (merged_adv[ks].to_i | v.to_i).to_s : v
          end
        end
        agent_wp.privileges_adv = merged_adv
        agent_wp.leader = true
        # populate_privileges_and_scopes would overwrite privileges_adv from user.roles_scope — keep merged adv for this setup.
        allow_any_instance_of(WorkspacePrivilege).to receive(:populate_privileges_and_scopes).and_return(true)
        agent_wp.save!(validate: false)
        @agent.reload.clear_cache
        @agent.make_current
        ticket = create_ticket(
          ticket_type: (TicketConstants::SERVICE_REQUEST),
          workspace_id: new_workspace.display_id,
          responder_id: @agent.id
        )
        user = add_test_agent(nil, user_role: 2)
        payload = create_approval_payload(user.id)
        stub_private_api
        @request.headers['Authorization'] = "Token #{auth_header}"
        post(:create, params: construct_params({ ticket_id: ticket.display_id, type: 'helpdesk_tickets', workspace_id: new_workspace.display_id }, payload)[:params])
        assert_response(200)
      ensure
        stub_public_api
      end
    end

    it "approvals create failure" do
      begin
        (user = add_test_agent(nil, user_role: 2)
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        stub_private_api
        create_approval(approvable_id: ticket.id, member_id: user.id)
        allow_any_instance_of(Itil::Approval).to receive(:save!).and_return(StandardError)
        payload = create_approval_payload(user.id)
        post(:create, construct_params({ ticket_id: ticket.display_id, type: "helpdesk_tickets" }, payload))
        assert_response(200))
      ensure
        stub_public_api

      end
    end
    it "approvals create invalid type" do
      user = add_test_agent(nil, user_role: 2)
      ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
      payload = create_approval_payload(user.id, 5)
      post(:create, construct_params({ ticket_id: ticket.display_id, type: "helpdesk_tickets" }, payload))
      assert_response(400)
      response_body = JSON.parse(response.body)
      expect((response_body["description"] == "Validation failed")).to be_truthy
    end
    it "approvals create invalid notified to" do
      user = add_test_agent(nil, user_role: 2)
      ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
      payload = create_approval_payload(0, 5)
      post(:create, construct_params({ ticket_id: ticket.display_id, type: "helpdesk_tickets" }, payload))
      assert_response(400)
      response_body = JSON.parse(response.body)
      expect((response_body["description"] == "Validation failed")).to be_truthy
    end
    it "approval template" do
      begin
        (
          ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
          stub_private_api
          @request.headers['Authorization'] = "Token #{auth_header}"
          get(:approval_template, params: controller_params(ticket_id: ticket.display_id, type: 'helpdesk_tickets'))
          assert_response(200)
        )
      ensure
        stub_public_api
      end
    end
    it "approval content" do
      user = add_test_agent
      ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
      approval = create_approval(approvable_id: ticket.id, member_id: user.id)
      content = Faker::Lorem.paragraph
      dummy_json = { subject: 'This is mock subject', content: content }.to_json
      allow(CloudAdapter::Storage).to receive(:read).and_return(dummy_json)
      stub_private_api
      @request.headers['Authorization'] = "Token #{auth_header}"
      get :approval_content, params: controller_params(ticket_id: ticket.display_id, id: approval.id)[:params]
      assert_response(200)
      response_body = JSON.parse(response.body)
      expect((response_body['content'] == content)).to be_truthy
    end
    it 'approval content throws access denied error if there is no access to approvable and its not their approval' do
      user = add_test_agent
      ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
      approval = create_approval(approvable_id: ticket.id, member_id: user.id)
      allow_any_instance_of(Itil::Approval).to receive(:can_be_approved_by?).and_return(false)
      allow_any_instance_of(Itil::ApiApprovalsController).to receive(:check_permission?).and_return(false)
      stub_private_api
      get :approval_content, params: controller_params(ticket_id: ticket.display_id, id: approval.id)[:params]
      assert_response(403)
    end
    it "approval content throws item not found error if the approval doesn't belongs to the ticket" do
      user = add_test_agent
      ticket1 = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
      ticket2 = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
      approval = create_approval(approvable_id: ticket1.id, member_id: user.id)
      allow_any_instance_of(Itil::Approval).to receive(:can_be_approved_by?).and_return(false)
      allow_any_instance_of(Itil::ApiApprovalsController).to receive(:check_permission?).and_return(true)
      stub_private_api
      get :approval_content, params: controller_params(ticket_id: ticket2.display_id, id: approval.id)[:params]
      assert_response(404)
    end
    it 'approval content when the approval belongs to the ticket' do
      user = add_test_agent
      ticket1 = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
      approval = create_approval(approvable_id: ticket1.id, member_id: user.id)
      allow_any_instance_of(Itil::Approval).to receive(:can_be_approved_by?).and_return(false)
      allow_any_instance_of(Itil::ApiApprovalsController).to receive(:check_permission?).and_return(true)
      stub_private_api
      get :approval_content, params: controller_params(ticket_id: ticket1.display_id, id: approval.id)[:params]
      assert_response(200)
    end

    it "approval content key error" do
      user = add_test_agent
      ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
      approval = create_approval(approvable_id: ticket.id, member_id: user.id)
      expect(CloudAdapter::Storage).to receive(:read).and_raise(Aws::S3::Errors::NoSuchKey.new("test", "test"))
      stub_private_api
      @request.headers['Authorization'] = "Token #{auth_header}"
      get(:approval_content, params: controller_params(id: approval.id, ticket_id: ticket.display_id)[:params])
      assert_response(200)
    end
    it "approval content exception" do
      user = add_test_agent
      ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
      approval = create_approval(approvable_id: ticket.id, member_id: user.id)
      expect(CloudAdapter::Storage).to receive(:read).and_raise(StandardError)
      stub_private_api
      @request.headers['Authorization'] = "Token #{auth_header}"
      get(:approval_content, params: controller_params(id: approval.id, ticket_id: ticket.display_id)[:params])
      assert_response(500)
    end

    it 'approval content thrown 404 if ticketid is not found in request params' do
      user = add_test_agent
      ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
      approval = create_approval(approvable_id: ticket.id, member_id: user.id)
      allow_any_instance_of(Itil::Approval).to receive(:member_id).and_return(Faker::Number.number(digits: 4))
      allow_any_instance_of(Itil::Approval).to receive(:delegatee_id).and_return(Faker::Number.number(digits: 4))
      stub_private_api
      get :approval_content, params: controller_params(id: approval.id)[:params]
      assert_response(404)
    end
    it "query approval invalid user access" do
      primary_workspace = Workspace.primary_workspace
      test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_tickets manage_tickets])
      ws_info = {
        workspace_info: [
          { workspace_id: primary_workspace.display_id, roles: [{ role_id: test_role.id, role_type: 2  }] },
          { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      logged_in_user = add_test_agent(@account, ws_info)
      invalid_user = add_test_agent(@account, ws_info)
      allow_any_instance_of(Itil::ApiApprovalsController).to receive(:current_user).and_return(invalid_user)
      allow_any_instance_of(Itil::ApiApprovalsController).to receive(:api_current_user).and_return(invalid_user)
      ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST), responder_id: invalid_user.id)
      create_approval(approvable_id: ticket.id, member_id: logged_in_user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], type: 1)
      stub_private_api
      get(:query_approval, params: controller_params(ticket_id: ticket.display_id, type: 'helpdesk_tickets', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)[:params])
      assert_response(200)
      resp = JSON.parse(response.body)
      expect((resp["id"] == nil)).to be_truthy
    end
    it "query approval invalid approval status" do
      begin
        (
          primary_workspace = Workspace.primary_workspace
          test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_tickets manage_tickets])
          ws_info = {
            workspace_info: [
              { workspace_id: primary_workspace.display_id, roles: [{ role_id: test_role.id, role_type: 2  }] },
              { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, roles: [{ role_id: test_role.id, role_type: 2  }] }
            ]
          }
          logged_in_user = add_test_agent(@account, ws_info)
          allow_any_instance_of(Itil::ApiApprovalsController).to receive(:current_user).and_return(logged_in_user)
          allow_any_instance_of(Itil::ApiApprovalsController).to receive(:api_current_user).and_return(logged_in_user)
          ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST), responder_id: logged_in_user.id)
          create_approval(approvable_id: ticket.id, member_id: logged_in_user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled], type: 1)
          stub_private_api
          get(:query_approval, params: controller_params(ticket_id: ticket.display_id, type: 'helpdesk_tickets', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)[:params])
          assert_response(200)
          resp = JSON.parse(response.body)
          expect((resp['id'] == nil)).to be_truthy
        )
      ensure

      end
    end
    it "query approval" do
      begin
        (
          primary_workspace = Workspace.primary_workspace
          test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_tickets manage_tickets])
          ws_info = {
            workspace_info: [
              { workspace_id: primary_workspace.display_id, roles: [{ role_id: test_role.id, role_type: 2  }] },
              { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, roles: [{ role_id: test_role.id, role_type: 2  }] }
            ]
          }
          logged_in_user = add_test_agent(@account, ws_info)
          log_in(logged_in_user)
          allow_any_instance_of(Itil::ApiApprovalsController).to receive(:current_user).and_return(logged_in_user)
          allow_any_instance_of(Itil::ApiApprovalsController).to receive(:api_current_user).and_return(logged_in_user)
          ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST), responder_id: logged_in_user.id)
          approval = create_approval(approvable_id: ticket.id, member_id: logged_in_user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], type: 1)
          stub_private_api
          get(:query_approval, params: controller_params(ticket_id: ticket.display_id, type: 'helpdesk_tickets', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)[:params])
          assert_response(200)
          resp = JSON.parse(response.body)
          expect((resp['approval']['id'] == approval.id)).to be_truthy
        )
      ensure
      end
    end
    it "approval list" do
      begin
        (agent = add_test_agent
        login_as(agent)
        change_approvals = []
        sr_approvals = []
        stub_private_api
        2.times do
          (sr_approvals << create_approval(approvable_type: "Helpdesk::Ticket", member_id: agent.id))
        end
        get(:approval_list, controller_params(order_type: :asc, count: true, version: "_", format: :json))
        assert_response(200)
        actual_res = JSON.parse(response.body)
        expected_res = Itil::ApprovalBlueprint.render_as_json((change_approvals + sr_approvals), view: :agent_approval_widget, root: :approvals, meta: ({ count: (change_approvals.length + sr_approvals.length) }))
        expect(expected_res).to(eq(actual_res)))
      ensure
        stub_public_api
      end
    end
    it "approval list displays only change pending approvals with priority filter" do
      begin
        (agent = add_test_agent
        login_as(agent)
        change_approvals = []
        3.times do
          (change_approvals << create_approval(approvable_type: "Itil::Change", member_id: agent.id))
        end
        change_approvals.each_with_index do |approval, index|
          change = approval.approvable
          change.update_column(:priority, (index + 1))
        end
        stub_private_api
        get(:approval_list, controller_params(approval_filter: "change", approval_view: "pending", order_type: "asc", order_by: "priority", count: true))
        assert_response(200)
        actual_res = JSON.parse(response.body)
        expected_res = Itil::ApprovalBlueprint.render_as_json(change_approvals, view: :agent_approval_widget, root: :approvals, meta: ({ count: change_approvals.length }))
        expect(expected_res).to(eq(actual_res)))
      ensure
        stub_public_api
      end
    end
    it "approval list displays only change historic approvals" do
      begin
        (agent = add_test_agent
        login_as(agent)
        change_approvals = []
        3.times do
          (change_approvals << create_approval(approvable_type: "Itil::Change", member_id: agent.id, status: 1))
        end
        stub_private_api
        get(:approval_list, controller_params(approval_filter: "change", approval_view: "historic", order_type: "asc", count: true))
        assert_response(200)
        actual_res = JSON.parse(response.body)
        expected_res = Itil::ApprovalBlueprint.render_as_json(change_approvals, view: :agent_approval_widget, root: :approvals, meta: ({ count: change_approvals.length }))
        expect(expected_res).to(eq(actual_res)))
      ensure
        stub_public_api
      end
    end
    it "approval list displays only service item historic approvals with status filter" do
      begin
        expect(BaseRedis).to receive(:sorted_key_exists).exactly(2).times.and_return(true)
        (agent = add_test_agent
        login_as(agent)
        sr_approvals = []
        3.times do
          (sr_approvals << create_approval(approvable_type: "Helpdesk::Ticket", member_id: agent.id, status: 1))
        end
        create_approval(approvable_type: "Itil::Change", member_id: agent.id, status: 1)
        stub_private_api
        get(:approval_list, controller_params(approval_filter: "ticket", approval_view: "historic", order_type: "asc", order_by: "status", count: true))
        assert_response(200)
        actual_res = JSON.parse(response.body)
        expected_res = Itil::ApprovalBlueprint.render_as_json(sr_approvals, view: :agent_approval_widget, root: :approvals, meta: ({ count: sr_approvals.length }))
        expect(expected_res).to(eq(actual_res)))
      ensure
        stub_public_api
      end
    end
    it "approval list with invalid param" do
      begin
        (stub_private_api
        get(:approval_list, controller_params(approval_filter: "ticket", approval_view: "historic", order_type: "asc", order_by: "approval_status", count: true))
        assert_response(400)
        response_data = parse_response(response.body).deep_symbolize_keys
        expect("It should be one of these values: 'created_at,priority,status'").to(eq(response_data[:errors][0][:message])))
      ensure
        stub_public_api
      end
    end

    it 'approval list display with empty meta_info when count is not send' do
      agent = add_test_agent
      login_as(agent)
      sr_approvals = [create_approval(approvable_type: 'Helpdesk::Ticket', member_id: agent.id, status: 1)]
      create_approval(approvable_type: 'Itil::Change', member_id: agent.id, status: 1)
      stub_private_api
      get(:approval_list, params: controller_params(approval_filter: 'ticket', approval_view: 'historic', order_type: 'asc', order_by: 'status')[:params])
      assert_response(200)
      actual_res = JSON.parse(response.body)
      expect(actual_res['approvals'][0]).to match_json_expression(approval_response(sr_approvals[0]))
    end

    it 'ticket/change approval list for mobile request' do
      begin
        agent = add_test_agent
        login_as(agent)
        change_approvals = []
        sr_approvals = []
        stub_private_api
        3.times do
          change_approvals << create_approval(approvable_type: 'Itil::Change', member_id: agent.id)
        end
        2.times do
          sr_approvals << create_approval(approvable_type: 'Helpdesk::Ticket', member_id: agent.id)
        end
        allow(@controller).to receive(:is_native_mobile?).and_return(true)
        get :approval_list, params: controller_params(order_type: :asc, count: true, version: '_', format: :json)[:params]
        assert_response(200)
        actual_res = JSON.parse(response.body)
        expected_res = Itil::ApprovalBlueprint.render_as_json(change_approvals + sr_approvals, view: :agent_approval_widget, root: :approvals, meta: { count: change_approvals.length + sr_approvals.length }, mobile_request: true)
        expect(expected_res).to eq(actual_res)
        approvals_resp = actual_res['approvals'].first
        expect(approvals_resp['approvable']).to have_key('requester')
      ensure
        stub_public_api
        User.reset_current
      end
    end

    it "public api approvals create" do
      begin
        (stub_public_api
        user = add_test_agent(nil, user_role: 2)
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        payload = create_approval_payload(user.id, 2, false)
        post(:create, construct_params({ ticket_id: ticket.display_id, approver_id: user.id }, payload))
        assert_response(200))
      ensure
        (result = parse_response(@response.body)
        @account.approvals.find(result["approval"]["id"])&.destroy!
        user&.destroy
        ticket&.destroy)
      end
    end
    it 'redis should be set when re-requesting same approval in public api approvals create' do
      begin
        stub_public_api
        user = add_test_agent(nil, user_role: 2)
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        create_approval({approvable_id: ticket.id, member_id: user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approvable_type: 'Helpdesk::Ticket'})
        expect(ticket.reload.approvals.size).to eq(1)
        payload = create_approval_payload(user.id, 2, false)
        post(:create, params: construct_params({ ticket_id: ticket.display_id, approver_id: user.id }, payload)[:params])
        assert_response(200)
        expect(ticket.reload.approvals.size).to eq(1)
        redis_key = Itil::RedisKeys::API_V2_CREATE_APPROVAL_FOR_REQUESTED_APPROVABLE
        expect(BaseRedis.smembers(redis_key).include?(Account.current.id.to_s)).to be_truthy
      ensure
        ticket&.approvals.destroy_all
        user&.destroy
        ticket&.destroy
      end
    end
    it 'it should not alter redis when re-requesting same approval in public api approvals create when account is already added' do
      begin
        stub_public_api
        redis_key = Itil::RedisKeys::API_V2_CREATE_APPROVAL_FOR_REQUESTED_APPROVABLE
        BaseRedis.sadd(redis_key, Account.current.id)
        redis_entries_count = BaseRedis.smembers(redis_key).size
        user = add_test_agent(nil, user_role: 2)
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        create_approval({approvable_id: ticket.id, member_id: user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approvable_type: 'Helpdesk::Ticket'})
        expect(ticket.reload.approvals.size).to eq(1)
        payload = create_approval_payload(user.id, 2, false)
        post(:create, params: construct_params({ ticket_id: ticket.display_id, approver_id: user.id }, payload)[:params])
        assert_response(200)
        expect(ticket.reload.approvals.size).to eq(1)
        expect(BaseRedis.smembers(redis_key).include?(Account.current.id.to_s)).to be_truthy
        expect(BaseRedis.smembers(redis_key).size).to eq(redis_entries_count)
      ensure
        ticket&.approvals.destroy_all
        user&.destroy
        ticket&.destroy
      end
    end
    it "public api approvals create with empty email content" do
      begin
        (stub_public_api
        user = add_test_agent(nil, user_role: 2)
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        payload = create_approval_payload(user.id, 2, false)
        payload[:email_content] = ""
        post(:create, construct_params({ ticket_id: ticket.display_id, approver_id: user.id }, payload))
        assert_response(200))
      ensure
        (result = parse_response(@response.body)
        @account.approvals.find(result["approval"]["id"])&.destroy!
        user&.destroy
        ticket&.destroy)
      end
    end

    it 'public api approvals create for closed ticket' do
      stub_public_api
      user = add_test_agent(nil, user_role: 2)
      ticket = create_ticket(ticket_type: TicketConstants::SERVICE_REQUEST, status: ::Ticket::TicketField::TicketStatus::CLOSED)
      payload = create_approval_payload(user.id, 2, false)
      post :create, params: construct_params({ ticket_id: ticket.display_id, approver_id: user.id }, payload)[:params]
      assert_response(400)
      response_body = JSON.parse(response.body)
      expect(response_body['description']).to eq('Validation failed')
      expect(response_body['errors'][0]['message']).to eq(ErrorConstants::ERROR_MESSAGES[:cannot_perform_action_on_closed_ticket])
    end

    it 'public api approvals for soft deleted ticket' do
      stub_public_api
      user = add_test_agent(nil, user_role: 2)
      ticket = create_ticket(ticket_type: TicketConstants::SERVICE_REQUEST)
      ticket.deleted = true
      ticket.save
      payload = create_approval_payload(user.id, 5, false)
      post :create, params: construct_params({ ticket_id: ticket.display_id, approver_id: user.id }, payload)[:params]
      assert_response(403)
      response_body = JSON.parse(response.body)
      expect(response_body['message']).to eq(ErrorConstants::ERROR_MESSAGES[:cannot_perform_action_on_deleted_ticket])
    end

    it "public api approvals for invalid approver id" do
      begin
        (stub_public_api
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        payload = create_approval_payload(99999, 2, false)
        post(:create, construct_params({ ticket_id: ticket.display_id, approver_id: 99999 }, payload))
        assert_response(400)
        response_body = JSON.parse(response.body)
        expect((response_body["description"] == "Validation failed")).to be_truthy
        expect(response_body["errors"][0]["message"]).to(eq(ErrorConstants::ERROR_MESSAGES[:approver_not_found])))
      ensure
        ticket&.destroy
      end
    end
    it 'should get approvals for archived ticket' do
      stub_private_api
      allow(Config).to receive(:archival).and_return(Config.new({config: {archive_ticket_after: 0}}))
      allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
      test_tkt = create_ticket({ticket_type: 'Service Request', status: 5})
      tkt_id = test_tkt.id
      tkt_display_id = test_tkt.display_id
      FactoryBot.create(:itil_approvals,
                                    user: @agent,
                                    member: User.first,
                                    delegatee: User.last,
                                    approvable_id: tkt_id,
                                    approvable_type: 'Helpdesk::Ticket',
                                    approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:anyone),
                                    level_id: 1,
                                    approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
      Archive::TicketWorker.new.perform(tkt_id)
      arch_ticket = Account.current.archived_tickets.find_by(ticket_id: tkt_id)
      expect(arch_ticket).should_not be_nil
      test_tkt = Account.current.tickets.where(id: tkt_id)
      assert_empty(test_tkt)
      get :index, controller_params({ticket_id: tkt_display_id, type: 'ticket'})
      expect(response).to be_successful
      Rails.logger.info response.body
      response.body.should =~ /#{User.first.id}/
    ensure
      stub_public_api
    end

    context 'Delegation removal cases' do
      context 'Flag disabled scenario' do
        it 'Should nullify delegatee_id of approvals when delegation is removed' do
          test_user = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id})
          delegate_record = FactoryBot.build(:delegations, user_id: @agent.id, delegatee_id: test_user.id, start_date: Time.zone.now.strftime('%d-%m-%Y %H:%M%P'), end_date: (Time.zone.now + 1.day).strftime('%d-%m-%Y %H:%M%P'), notes: Faker::Name.name)
          delegate_record.save
          ticket = create_ticket
          approval = create_approval(approvable_id: ticket.id, member_id: @agent.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], delegatee_id: test_user.id)
          expect(approval.reload.delegatee_id).to be_present
          delegate_record.destroy
          expect(approval.reload.delegatee_id).to be_blank
        end
      end

      context 'Flag enabled scenario' do
        before(:each) do
          allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
        end

        def client_type
          Approvals::V1::Private::Client
        end

        def service_name
          :Private
        end

        def rpc_name
          :BulkUpdateApprovals
        end

        it 'Should nullify delegatee_id of approvals when delegation is removed' do
          test_user = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id})
          delegate_record = FactoryBot.build(:delegations, user_id: @agent.id, delegatee_id: test_user.id, start_date: Time.zone.now.strftime('%d-%m-%Y %H:%M%P'), end_date: (Time.zone.now + 1.day).strftime('%d-%m-%Y %H:%M%P'), notes: Faker::Name.name)
          delegate_record.save
          mocked_response_hash = multi_status_response(response: true)
          GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
          delegate_record.destroy
        end
      end
    end

    context 'Support public filter api for change and ticket' do

      before(:each) do
        stub_public_api

      end

      before_all do
        @ticket = create_ticket(ticket_type: TicketConstants::SERVICE_REQUEST)
        @change = create_change({ requester_id: @agent.id })
        @ticket_approval = create_approval({approvable_id: @ticket.id, member_id: User.first.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approvable_type: 'Helpdesk::Ticket'})
        @change_approval = create_approval({approvable_id: @change.id, member_id: User.first.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approvable_type: 'Itil::Change'})
      end

      it 'get tickets approvals based on filter condition' do
        allow(@controller).to receive(:get_accessible_approvals_query).and_return(nil)
        get :filter_approval, params: controller_params({parent: 'ticket', parent_id: @ticket.display_id, status: 'requested'})[:params]
        response_body = JSON.parse(response.body)
        filter_approval = response_body['approvals'].select { |aprvl| aprvl['id'] == @ticket_approval.id }[0]
        expect(filter_approval['parent_id']).to be_eql(@ticket.display_id)
        assert_response(200)
      end

      it 'get tickets approvals based on filter condition' do
        get :filter_approval, params: controller_params({parent: 'ticket', parent_id: @ticket.display_id, status: 'requested'})[:params]
        response_body = JSON.parse(response.body)
        filter_approval = response_body['approvals'].select { |aprvl| aprvl['id'] == @ticket_approval.id }[0]
        expect(filter_approval['parent_id']).to be_eql(@ticket.display_id)
        assert_response(200)
      end

      it 'get changes approvals based on filter condition' do
        get :filter_approval, params: controller_params({parent: 'change', parent_id: @change.display_id, status: 'requested'})[:params]
        response_body = JSON.parse(response.body)
        filter_approval = response_body['approvals'].select { |aprvl| aprvl['id'] == @change_approval.id }[0]
        expect(filter_approval['parent_id']).to be_eql(@change.display_id)
        assert_response(200)
      end

      it 'can view approval even user doesnt have access to ticket but he/she is member' do
        new_user = add_test_agent(@account)
        login_as(new_user)
        restricted_group = create_group_with_agents(@account, {restricted: true, leader_list: [@agent.id], agent_list: [@agent.id]})
        test_tkt = create_ticket({ticket_type: TicketConstants::SERVICE_REQUEST}, restricted_group)
        approval = create_approval({approvable_id: test_tkt.id, member_id: new_user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], approvable_type: 'Helpdesk::Ticket'})
        get :filter_approval, params: controller_params({parent: 'ticket', status: 'approved'})[:params]
        response_body = JSON.parse(response.body)
        filter_approval = response_body['approvals'].select { |aprvl| aprvl['id'] == approval.id }[0]
        expect(filter_approval['parent_id']).to be_eql(test_tkt.display_id)
        assert_response(200)
      end

      it 'can view approval even user doesnt have access to change but he/she is member' do
        new_user = agent_with_manage_ticket_privilege
        login_as(new_user)
        approval = create_approval({approvable_id: @change.id, member_id: new_user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], approvable_type: 'Itil::Change'})
        get :filter_approval, params: controller_params({parent: 'change', status: 'approved', approver_id: new_user.id})[:params]
        response_body = JSON.parse(response.body)
        filter_approval = response_body['approvals'].select { |aprvl| aprvl['id'] == approval.id }[0]
        expect(filter_approval['parent_id']).to be_eql(@change.display_id)
        assert_response(200)
      end

      it 'get ticket approvals for that workspace in which user has ticket permission' do

        workspace =  Workspace.primary_workspace
        allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
        role = create_role(name: Faker::Name.name, privilege_list: (%w[manage_tickets]))
        test_agent = add_test_esm_agent(@account, workspace_info: ([{ workspace_id: workspace.display_id, roles: ([{ role_id: role.id, scope: 0 }]) }]))
        test_tkt = create_ticket({ticket_type: TicketConstants::SERVICE_REQUEST, workspace_id: workspace.display_id})
        login_as(test_agent)
        approval = create_approval({approvable_id: test_tkt.id, member_id: test_agent.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approvable_type: 'Helpdesk::Ticket'})
        get :filter_approval, params: controller_params({parent: 'ticket', status: 'requested'})[:params]
        response_body = JSON.parse(response.body)
        filter_approval = response_body['approvals'].select { |aprvl| aprvl['id'] == approval.id }[0]
        expect(filter_approval['parent_id']).to be_eql(test_tkt.display_id)
        assert_response(200)
      end

      it 'get change approvals for that workspace in which user has view change permission' do

        workspace =  Workspace.primary_workspace
        allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
        role = create_role(name: Faker::Name.name, privilege_list: (%w[view_changes]))
        test_agent = add_test_esm_agent(@account, workspace_info: ([{ workspace_id: workspace.display_id, roles: ([{ role_id: role.id, scope: 0 }]) }]))
        login_as(test_agent)
        test_change = create_change({ requester_id: @agent.id, workspace_id: workspace.display_id })
        approval = create_approval({approvable_id: test_change.id, member_id: User.first.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approvable_type: 'Itil::Change'})
        get :filter_approval, params: controller_params({parent: 'change', status: 'requested'})[:params]
        response_body = JSON.parse(response.body)
        filter_approval = response_body['approvals'].select { |aprvl| aprvl['id'] == approval.id }[0]
        expect(filter_approval['parent_id']).to be_eql(test_change.display_id)
        assert_response(200)
      end

      it 'get tickets approvals based on delegatee id' do
        tkt_approval = create_approval({delegatee_id: @agent.id, member_id: User.first.id, approvable_id: @ticket.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approvable_type: 'Helpdesk::Ticket'})
        login_as(@agent)
        get :filter_approval, params: controller_params({parent: 'ticket', delegatee_id: @agent.id})[:params]
        response_body = JSON.parse(response.body)
        filter_approval = response_body['approvals'].select { |aprvl| aprvl['id'] == tkt_approval.id }[0]
        expect(filter_approval['parent_id']).to be_eql(@ticket.display_id)
        assert_response(200)
      end

      it 'render 400 when parent id is archived ticket id' do
        stub_archived_lego_record
        test_tkt = create_ticket({ticket_type: TicketConstants::SERVICE_REQUEST, status: 5})
        create_approval({delegatee_id: @agent.id, member_id: User.first.id, approvable_id: test_tkt.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approvable_type: 'Helpdesk::Ticket'})
        Archive::TicketWorker.new.perform(ticket_id: test_tkt.id)
        get :filter_approval, params: controller_params({parent: 'ticket', parent_id: test_tkt.display_id})[:params]
        response_body = JSON.parse(response.body)
        assert_response(400)
        expect(response_body['errors'][0]['message']).to be_eql(ErrorConstants::ERROR_MESSAGES[:cant_perform_action_on_archived_ticket])
      end

      it 'render 400 when delegatee id is invalid' do
        get :filter_approval, params: controller_params({parent: 'ticket', delegatee_id: Faker::Number.number(digits: 6)})[:params]
        response_body = JSON.parse(response.body)
        expect(response_body['errors'][0]['message']).to be_eql(ErrorConstants::ERROR_MESSAGES[:delegatee_not_found])
        assert_response(400)
      end

      it 'render 400 when there is no parent field' do
        get :filter_approval, params: controller_params({parent_id: @ticket.display_id, status: 'requested'})[:params]
        response_body = JSON.parse(response.body)
        expect(response_body['errors'][0]['message']).to be_eql('This field cannot be empty')
        assert_response(400)
      end

      it 'render 400 when parent id is invalid' do
        get :filter_approval, params: controller_params({parent: 'ticket', parent_id: Faker::Number.number(digits: 6), status: 'requested'})[:params]
        response_body = JSON.parse(response.body)
        expect(response_body['errors'][0]['message']).to be_eql(ErrorConstants::ERROR_MESSAGES[:invalid_parent_id])
        assert_response(400)
      end

      it 'render 400 when only parent field is available' do
        get :filter_approval, params: controller_params({parent: 'ticket'})[:params]
        assert_response(400)
      end
    end

    describe 'Approvals microservice cases' do
      describe 'Public api cases' do

        def client_type
          Approvals::V1::Public::Client
        end

        def service_name
          :Public
        end

        before(:each) do
          stub_public_api
          allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
          @user = add_test_agent
          @ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        end

        context 'List approvals cases' do
          def rpc_name
            :ListApprovals
          end

          it 'Should list ticket approvals without delegatee information' do
            mocked_response_hash = public_list_approvals_microservice_response(user: @user)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            get :index, params: controller_params(ticket_id: @ticket.display_id, type: 'helpdesk_tickets')[:params]
            assert_response(200)
            validate_json_schema(:public_list_approvals, JSON.parse(response.body))
          end

          it 'Should list ticket approvals with delegatee information' do
            delegatee_user = add_test_agent
            base_resp = public_approval_microservice_base_response(user: @user).merge(delegatee_id: delegatee_user.id)
            mocked_response_hash = public_list_approvals_microservice_response(response: base_resp)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            get :index, params: controller_params(ticket_id: @ticket.display_id, type: 'helpdesk_tickets')[:params]
            assert_response(200)
            validate_json_schema(:public_list_approvals, JSON.parse(response.body))
          end

          it 'Should list ticket approvals without any issue when user information is not available' do
            new_user = add_test_agent
            delegatee_user = add_test_agent
            base_resp = public_approval_microservice_base_response(user: new_user).merge(delegatee_id: delegatee_user.id, email_content: nil)
            mocked_response_hash = public_list_approvals_microservice_response(response: base_resp)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            new_user.delete
            delegatee_user.delete
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            get :index, params: controller_params(ticket_id: @ticket.display_id, type: 'helpdesk_tickets')[:params]
            assert_response(200)
            validate_json_schema(:public_list_approvals, JSON.parse(response.body))
          end

          it 'Should render 404 error when approvals service returns NOT_FOUND status code' do
            error = GRPC::BadStatus.new(GRPC::Core::StatusCodes::NOT_FOUND, 'Account not found', { 'error_attribute' => 'Account not found' })
            GrpcMock.stub_request(rpc_endpoint).to_raise(error)
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            get :index, params: controller_params(ticket_id: @ticket.display_id, type: 'helpdesk_tickets')[:params]
            assert_response(404)
          end

          it 'Should render 400 error when approvals service returns FAILED_PRECONDITION status code' do
            error = GRPC::BadStatus.new(GRPC::Core::StatusCodes::FAILED_PRECONDITION, 'Account not found', { 'error_attribute' => 'Account not found' })
            GrpcMock.stub_request(rpc_endpoint).to_raise(error)
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            get :index, params: controller_params(ticket_id: @ticket.display_id, type: 'helpdesk_tickets')[:params]
            assert_response(400)
          end

          it 'Should not throw error when ticket is archived', testID: '61666813' do
            mocked_response_hash = public_list_approvals_microservice_response(user: @user)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            allow(Config).to receive(:archival).and_return(Config.new({ config: { archive_ticket_after: 0 }}))
            allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
            test_tkt = create_ticket({ ticket_type: 'Service Request', status: 5 })
            create_approval(approvable_id: test_tkt.id, member_id: @user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approval_type: 3)
            stub_archived_lego_record
            allow_any_instance_of(Lego::ArchivedRecord).to receive(:id).and_return(Faker::Lorem.characters(number: 6))
            allow_any_instance_of(Lego::ArchivedRecord).to receive(:save).and_return(true)
            allow_any_instance_of(Lego::ArchivedRecord).to receive(:delete).and_return(true)
            Archive::TicketWorker.new.perform(test_tkt.id)
            arch_ticket = Account.current.archived_tickets.find_by(ticket_id: test_tkt.id)
            expect(arch_ticket).not_to be_nil
            Helpdesk::Archived::Ticket.get_sudo_archived_object(arch_ticket)
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            get :index, params: controller_params(ticket_id: test_tkt.display_id, type: 'helpdesk_tickets')[:params]
            assert_response(200)
            validate_json_schema(:public_list_approvals, JSON.parse(response.body))
          end
        end

        context 'Show approvals cases' do
          def rpc_name
            :ViewApproval
          end

          it 'Should render a ticket approval without delegatee information' do
            mocked_response_hash = public_show_approval_microservice_response(user: @user)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            get :show, params: controller_params(ticket_id: @ticket.display_id, type: 'helpdesk_tickets', id: 1)[:params]
            assert_response(200)
            expect(JSON.parse(response.body)['approval'].key?('approval_group')).to be_falsey
            validate_json_schema(:public_show_approval, JSON.parse(response.body))
          end

          it 'Should include approval_group in the response when parallel_approvals flag is enabled' do
            allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
            mocked_response_hash = public_show_approval_microservice_response(user: @user)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            get :show, params: controller_params(ticket_id: @ticket.display_id, type: 'helpdesk_tickets', id: 1)[:params]
            assert_response(200)
            expect(JSON.parse(response.body)['approval'].key?('approval_group')).to be_truthy
          end

          it 'Should render a ticket approval with delegatee information' do
            delegatee_user = add_test_agent
            base_resp = public_approval_microservice_base_response(user: @user).merge(delegatee_id: delegatee_user.id)
            mocked_response_hash = public_show_approval_microservice_response(response: base_resp)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            get :show, params: controller_params(ticket_id: @ticket.display_id, type: 'helpdesk_tickets', id: 1)[:params]
            assert_response(200)
            validate_json_schema(:public_show_approval, JSON.parse(response.body))
          end

          it 'Should render a ticket approval without any issue when user information is not available' do
            new_user = add_test_agent
            delegatee_user = add_test_agent
            base_resp = public_approval_microservice_base_response(user: new_user).merge(delegatee_id: delegatee_user.id, email_content: nil)
            mocked_response_hash = public_show_approval_microservice_response(response: base_resp)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            new_user.delete
            delegatee_user.delete
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            get :show, params: controller_params(ticket_id: @ticket.display_id, type: 'helpdesk_tickets', id: 1)[:params]
            assert_response(200)
            validate_json_schema(:public_show_approval, JSON.parse(response.body))
          end

          it 'Should render a ticket approval for spam ticket' do
            mocked_response_hash = public_show_approval_microservice_response(user: @user)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            spam_ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST), responder_id: @user.id, spam: true)
            get :show, params: controller_params(ticket_id: spam_ticket.display_id, type: 'helpdesk_tickets', id: 1)[:params]
            assert_response(200)
            validate_json_schema(:public_show_approval, JSON.parse(response.body))
          end

          it 'Should throw error when ticket is archived', testID: '61666814' do
            mocked_response_hash = public_show_approval_microservice_response(user: @user)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            allow(Config).to receive(:archival).and_return(Config.new({ config: { archive_ticket_after: 0 }}))
            allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
            test_tkt = create_ticket({ ticket_type: 'Service Request', status: 5 })
            create_approval(approvable_id: test_tkt.id, member_id: @user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approval_type: 3)
            stub_archived_lego_record
            allow_any_instance_of(Lego::ArchivedRecord).to receive(:id).and_return(Faker::Lorem.characters(number: 6))
            allow_any_instance_of(Lego::ArchivedRecord).to receive(:save).and_return(true)
            allow_any_instance_of(Lego::ArchivedRecord).to receive(:delete).and_return(true)
            Archive::TicketWorker.new.perform(test_tkt.id)
            arch_ticket = Account.current.archived_tickets.find_by(ticket_id: test_tkt.id)
            expect(arch_ticket).not_to be_nil
            Helpdesk::Archived::Ticket.get_sudo_archived_object(arch_ticket)
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            get :show, params: controller_params(ticket_id: test_tkt.display_id, type: 'helpdesk_tickets', id: 1)[:params]
            assert_response(200)
            validate_json_schema(:public_show_approval, JSON.parse(response.body))
          end
        end

        context 'Create approval cases' do
          def rpc_name
            :CreateApproval
          end

          it 'Should render create ticket approval response without delegatee information' do
            mocked_response_hash = public_show_approval_microservice_response(user: @user)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            req_payload = create_approval_payload(@user.id).merge(email_content: 'This is a test email content')
            post :create, params: construct_params({ ticket_id: @ticket.display_id, type: 'helpdesk_tickets' }, req_payload)[:params]
            assert_response(200)
            validate_json_schema(:public_show_approval, JSON.parse(response.body))
          end

          it 'Should throw error when invalid approval type is passed' do
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            req_payload = create_approval_payload(@user.id, 9).merge(email_content: 'This is a test email content')
            post :create, params: construct_params({ ticket_id: @ticket.display_id, type: 'helpdesk_tickets' }, req_payload)[:params]
            assert_response(400)
            expect(parsed_response['errors'][0]).to eq({ 'field' => 'approval_type', 'message' => "It should be one of these values: '1,2,3,4'", 'code' => 'invalid_value' })
          end

          it 'Should throw error when invalid approver id is passed' do
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            req_payload = create_approval_payload(Faker::Number.number(digits: 3).to_i, 2, false).merge(email_content: 'This is a test email content')
            post :create, params: construct_params({ ticket_id: @ticket.display_id, type: 'helpdesk_tickets' }.merge(req_payload), req_payload)[:params]
            assert_response(400)
            expect(parsed_response['errors'][0]).to eq({ 'field' => 'approver_id', 'message' => 'Approver Not Found', 'code' => 'invalid_value' })
          end

          it 'Should throw error when ticket is deleted' do
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            req_payload = create_approval_payload(@user.id).merge(email_content: 'This is a test email content')
            ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
            ticket.deleted = true
            ticket.save
            post :create, params: construct_params({ ticket_id: ticket.display_id, type: 'helpdesk_tickets' }, req_payload)[:params]
            assert_response(403)
            expect(parsed_response['message']).to eq("You can't perform this action on a deleted ticket")
          end

          it 'Should render create ticket approval response with delegatee information' do
            delegatee_user = add_test_agent
            base_resp = public_approval_microservice_base_response(user: @user).merge(delegatee_id: delegatee_user.id)
            mocked_response_hash = public_show_approval_microservice_response(response: base_resp)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            req_payload = create_approval_payload(@user.id).merge(email_content: 'This is a test email content')
            post :create, params: construct_params({ ticket_id: @ticket.display_id, type: 'helpdesk_tickets' }, req_payload)[:params]
            assert_response(200)
            validate_json_schema(:public_show_approval, JSON.parse(response.body))
          end

          it 'Should render create ticket approval response without any issue when user information is not available' do
            new_user = add_test_agent
            delegatee_user = add_test_agent
            base_resp = public_approval_microservice_base_response(user: new_user).merge(delegatee_id: delegatee_user.id, email_content: nil)
            mocked_response_hash = public_show_approval_microservice_response(response: base_resp)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            new_user.delete
            delegatee_user.delete
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            req_payload = create_approval_payload(@user.id).merge(email_content: 'This is a test email content')
            post :create, params: construct_params({ ticket_id: @ticket.display_id, type: 'helpdesk_tickets' }, req_payload)[:params]
            assert_response(200)
            validate_json_schema(:public_show_approval, JSON.parse(response.body))
          end

          it 'Should throw error when ticket is archived', testID: '61666812' do
            allow(Config).to receive(:archival).and_return(Config.new({ config: { archive_ticket_after: 0 }}))
            allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
            test_tkt = create_ticket({ ticket_type: 'Service Request', status: 5 })
            stub_archived_lego_record
            allow_any_instance_of(Lego::ArchivedRecord).to receive(:id).and_return(Faker::Lorem.characters(number: 6))
            allow_any_instance_of(Lego::ArchivedRecord).to receive(:save).and_return(true)
            allow_any_instance_of(Lego::ArchivedRecord).to receive(:delete).and_return(true)
            Archive::TicketWorker.new.perform(test_tkt.id)
            arch_ticket = Account.current.archived_tickets.find_by(ticket_id: test_tkt.id)
            expect(arch_ticket).not_to be_nil
            archival_object = Helpdesk::Archived::Ticket.get_sudo_archived_object(arch_ticket)
            allow(@controller).to receive(:fetch_parent_ticket).and_return(nil)
            allow(Helpdesk::Archived::Ticket).to receive(:load_archived_associations).and_return(archival_object)
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
            req_payload = create_approval_payload(@user.id).merge(email_content: 'This is a test email content')
            post :create, params: construct_params({ ticket_id: test_tkt.display_id, type: 'helpdesk_tickets' }, req_payload)[:params]
            assert_response(403)
            expect(parsed_response['message']).to eq("You can't perform this action on an archived ticket")
          end
        end

        context 'Cancel approval cases' do
          def rpc_name
            :CancelApproval
          end

          it 'Should render cancel ticket approval response without delegatee information' do
            mocked_response_hash = public_show_approval_microservice_response(user: @user)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            put :update, params: construct_params(id: 1, ticket_id: @ticket.display_id, approval_status: ({ id: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled] }))[:params]
            assert_response(200)
            expect(JSON.parse(response.body)['approval'].key?('approval_group')).to be_falsey
            validate_json_schema(:public_show_approval, JSON.parse(response.body))
          end

          it 'Should render cancel ticket approval response when parallel_approvals flag enabled' do
            allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
            mocked_response_hash = public_show_approval_microservice_response(user: @user)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            put :update, params: construct_params(id: 1, ticket_id: @ticket.display_id, approval_status: ({ id: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled] }))[:params]
            assert_response(200)
            expect(JSON.parse(response.body)['approval'].key?('approval_group')).to be_truthy
          end

          it 'Should render a ticket approval with delegatee information' do
            delegatee_user = add_test_agent
            base_resp = public_approval_microservice_base_response(user: @user).merge(delegatee_id: delegatee_user.id)
            mocked_response_hash = public_show_approval_microservice_response(response: base_resp)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            put :update, params: construct_params(id: 1, ticket_id: @ticket.display_id, approval_status: ({ id: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled] }))[:params]
            assert_response(200)
            validate_json_schema(:public_show_approval, JSON.parse(response.body))
          end

          it 'Should render a ticket approval without any issue when user information is not available' do
            new_user = add_test_agent
            delegatee_user = add_test_agent
            base_resp = public_approval_microservice_base_response(user: new_user).merge(delegatee_id: delegatee_user.id, email_content: nil)
            mocked_response_hash = public_show_approval_microservice_response(response: base_resp)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            new_user.delete
            delegatee_user.delete
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            put :update, params: construct_params(id: 1, ticket_id: @ticket.display_id, approval_status: ({ id: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled] }))[:params]
            assert_response(200)
            validate_json_schema(:public_show_approval, JSON.parse(response.body))
          end

          it 'Should throw error when request payload has invalid fields', testID: '61652900' do
            mocked_response_hash = public_show_approval_microservice_response(user: @user)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            put :update, params: construct_params(id: 1, ticket_id: @ticket.display_id, approval_status: ({ id: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled] }), test: 'test')[:params]
            assert_response(400)
            expect(parsed_response['errors'][0]).to eq({ 'field' => 'test', 'message' => 'Unexpected/invalid field in request', 'code' => 'invalid_field' })
          end

          it 'Should throw error when wrong status value is given', testID: '61652889' do
            mocked_response_hash = public_show_approval_microservice_response(user: @user)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            put :update, params: construct_params(id: 1, ticket_id: @ticket.display_id, approval_status: ({ id: 9 }))[:params]
            assert_response(400)
            expect(parsed_response['errors'][0]).to eq({ 'field' => 'approval_status', 'message' => 'Invalid status', 'code' => 'invalid_value' })
          end

          it 'Should throw error when ticket is deleted', testID: '61652893' do
            allow(Config).to receive(:archival).and_return(Config.new({ config: { archive_ticket_after: 0 }}))
            allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
            test_tkt = create_ticket({ ticket_type: 'Service Request' })
            test_tkt.deleted = true
            test_tkt.save
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            put :update, params: construct_params(id: 1, ticket_id: test_tkt.display_id, approval_status: ({ id: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled] }))[:params]
            assert_response(403)
            expect(parsed_response['message']).to eq("You can't perform this action on a deleted ticket")
          end

          it 'Should throw allow when ticket is spam', testID: '61652894' do
            mocked_response_hash = public_show_approval_microservice_response(user: @user)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            allow(Config).to receive(:archival).and_return(Config.new({ config: { archive_ticket_after: 0 }}))
            allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
            test_tkt = create_ticket({ ticket_type: 'Service Request' })
            test_tkt.spam = true
            test_tkt.save
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            put :update, params: construct_params(id: 1, ticket_id: test_tkt.display_id, approval_status: ({ id: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled] }))[:params]
            assert_response(200)
            validate_json_schema(:public_show_approval, JSON.parse(response.body))
          end

          it 'Should throw error when ticket is archived' do
            allow(Config).to receive(:archival).and_return(Config.new({ config: { archive_ticket_after: 0 }}))
            allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
            test_tkt = create_ticket({ ticket_type: 'Service Request', status: 5 })
            stub_archived_lego_record
            allow_any_instance_of(Lego::ArchivedRecord).to receive(:id).and_return(Faker::Lorem.characters(number: 6))
            allow_any_instance_of(Lego::ArchivedRecord).to receive(:save).and_return(true)
            allow_any_instance_of(Lego::ArchivedRecord).to receive(:delete).and_return(true)
            Archive::TicketWorker.new.perform(test_tkt.id)
            arch_ticket = Account.current.archived_tickets.find_by(ticket_id: test_tkt.id)
            expect(arch_ticket).not_to be_nil
            archival_object = Helpdesk::Archived::Ticket.get_sudo_archived_object(arch_ticket)
            allow(@controller).to receive(:fetch_parent_ticket).and_return(nil)
            allow(Helpdesk::Archived::Ticket).to receive(:load_archived_associations).and_return(archival_object)
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            put :update, params: construct_params(id: 1, ticket_id: test_tkt.display_id, approval_status: ({ id: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled] }))[:params]
            assert_response(403)
            expect(parsed_response['message']).to eq("You can't perform this action on an archived ticket")
          end
        end

        context 'Send Reminder cases' do
          def rpc_name
            :SendReminder
          end

          it 'Should send reminder' do
            logged_in_user = add_test_agent
            allow(@controller).to receive(:current_user).and_return(logged_in_user)
            allow(@controller).to receive(:api_current_user).and_return(logged_in_user)
            allow(@controller).to receive(:view_ticket_permission?).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            mocked_response_hash = { 'success' => true}
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
            allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
            ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST), responder_id: logged_in_user.id)
            approval = create_approval(approvable_id: ticket.id, member_id: @user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approval_type: 3)
            put :resend, params: controller_params(id: approval.id, ticket_id: ticket.display_id, type: 'helpdesk_tickets')[:params], format: :json
            assert_response(200)
          end

          it 'Should send reminder when ticket is in spam', testID: '61652933' do
            logged_in_user = add_test_agent
            allow(@controller).to receive(:current_user).and_return(logged_in_user)
            allow(@controller).to receive(:api_current_user).and_return(logged_in_user)
            allow(@controller).to receive(:view_ticket_permission?).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            mocked_response_hash = { 'success' => true}
            test_tkt = create_ticket({ ticket_type: 'Service Request' })
            test_tkt.spam = true
            test_tkt.save
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
            allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
            approval = create_approval(approvable_id: test_tkt.id, member_id: @user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approval_type: 3)
            put :resend, params: controller_params(id: approval.id, ticket_id: test_tkt.display_id, type: 'helpdesk_tickets')[:params], format: :json
            assert_response(200)
          end

          it 'Should throw error when ticket is deleted', testID: '61652932' do
            allow(Config).to receive(:archival).and_return(Config.new({ config: { archive_ticket_after: 0 }}))
            allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
            test_tkt = create_ticket({ ticket_type: 'Service Request' })
            test_tkt.deleted = true
            test_tkt.save
            approval = create_approval(approvable_id: test_tkt.id, member_id: @user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approval_type: 3)
            allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
            allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
            put :resend, params: controller_params(id: approval.id, ticket_id: test_tkt.display_id, type: 'helpdesk_tickets')[:params], format: :json
            assert_response(403)
            expect(parsed_response['message']).to eq("You can't perform this action on a deleted ticket")
          end

          it 'Should throw error when ticket is archived', testID: '61666816' do
            allow(Config).to receive(:archival).and_return(Config.new({ config: { archive_ticket_after: 0 }}))
            allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
            test_tkt = create_ticket({ ticket_type: 'Service Request', status: 5 })
            approval = create_approval(approvable_id: test_tkt.id, member_id: @user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approval_type: 3)
            stub_archived_lego_record
            allow_any_instance_of(Lego::ArchivedRecord).to receive(:id).and_return(Faker::Lorem.characters(number: 6))
            allow_any_instance_of(Lego::ArchivedRecord).to receive(:save).and_return(true)
            allow_any_instance_of(Lego::ArchivedRecord).to receive(:delete).and_return(true)
            Archive::TicketWorker.new.perform(test_tkt.id)
            arch_ticket = Account.current.archived_tickets.find_by(ticket_id: test_tkt.id)
            expect(arch_ticket).not_to be_nil
            archival_object = Helpdesk::Archived::Ticket.get_sudo_archived_object(arch_ticket)
            allow(@controller).to receive(:fetch_parent_ticket).and_return(nil)
            allow(Helpdesk::Archived::Ticket).to receive(:load_archived_associations).and_return(archival_object)
            allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
            allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
            put :resend, params: controller_params(id: approval.id, ticket_id: test_tkt.display_id, type: 'helpdesk_tickets')[:params], format: :json
            assert_response(403)
            expect(parsed_response['message']).to eq("You can't perform this action on an archived ticket")
          end
        end

        context 'Filter approvals cases' do
          it 'Should filter ticket approvals' do
            res = Faraday::Response.new(status: 200, body: public_filter_approval_microservice_response(user: @user))
            allow_any_instance_of(ApprovalServiceProxy).to receive(:call).and_return(res)
            get :filter_approval, params: controller_params({parent: 'ticket', parent_id: @ticket.display_id, status: 'requested'})[:params]
            assert_response(200)
          end

          it 'Should not throw validation error for filter ticket approvals' do
            res = Faraday::Response.new(status: 200, body: public_filter_approval_microservice_response(user: @user))
            allow_any_instance_of(ApprovalServiceProxy).to receive(:call).and_return(res)
            get :filter_approval, params: controller_params[:params]
            expect(Itil::ApprovalValidation).to_not receive(:valid?)
            assert_response(200)
          end

          it 'Should not throw delegation error for filter ticket approvals' do
            res = Faraday::Response.new(status: 200, body: public_filter_approval_microservice_response(user: @user))
            allow_any_instance_of(ApprovalServiceProxy).to receive(:call).and_return(res)
            get :filter_approval, params: controller_params({ approver_id: Faker::Number.number })[:params]
            expect(Itil::ApprovalDelegator).to_not receive(:valid?)
          end
        end
      end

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

        context 'List approvals cases' do
          def rpc_name
            :ListApprovals
          end

          it 'Should list ticket approvals without delegatee information' do
            mocked_response_hash = private_list_approvals_microservice_response(user: @user)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
            get :index, params: controller_params(ticket_id: @ticket.display_id, type: 'helpdesk_tickets')[:params]
            assert_response(200)
            validate_json_schema(:private_list_approvals, JSON.parse(response.body))
          end

          it 'Should list ticket approvals with remark delegatee information' do
            mocked_response_hash = private_list_approvals_microservice_response(user: @user)
            usr = add_test_agent
            mocked_response_hash[:approvals].first[:remark] = [{status: 1, data: '', delegate_id: usr.id}]
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
            get :index, params: controller_params(ticket_id: @ticket.display_id, type: 'helpdesk_tickets')[:params]
            assert_response(200)
            resp_body = JSON.parse(response.body)
            validate_json_schema(:private_list_approvals, resp_body)
            expect(usr.id).to(eq(resp_body['approvals'].first['remark'].first['delegate_id']))
            expect(usr.id).to(eq(resp_body['approvals'].first['remark'].first['delegatee']['id']))
            expect(usr.name).to(eq(resp_body['approvals'].first['remark'].first['delegatee']['name']))
          end

          it 'Should list ticket approvals with remark invalid delegatee information' do
            mocked_response_hash = private_list_approvals_microservice_response(user: @user)
            invalid_user_id = Account.current.all_users.last.id + 65869
            mocked_response_hash[:approvals].first[:remark] = [{status: 1, data: '', delegate_id: invalid_user_id}] # Invalid user id
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
            get :index, params: controller_params(ticket_id: @ticket.display_id, type: 'helpdesk_tickets')[:params]
            assert_response(200)
            resp_body = JSON.parse(response.body)
            validate_json_schema(:private_list_approvals, resp_body)
            expect(invalid_user_id).to(eq(resp_body['approvals'].first['remark'].first['delegate_id']))
            expect(nil).to(eq(resp_body['approvals'].first['remark'].first['delegatee']))
          end

          it 'Should list ticket approvals with remark no delegatee information' do
            mocked_response_hash = private_list_approvals_microservice_response(user: @user)
            mocked_response_hash[:approvals].first[:remark] = [{status: 1, data: '', delegate_id: nil}]
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
            get :index, params: controller_params(ticket_id: @ticket.display_id, type: 'helpdesk_tickets')[:params]
            assert_response(200)
            resp_body = JSON.parse(response.body)
            validate_json_schema(:private_list_approvals, resp_body)
            expect(nil).to(eq(resp_body['approvals'].first['remark'].first['delegate_id']))
            expect(nil).to(eq(resp_body['approvals'].first['remark'].first['delegatee']))
          end

          it 'Should list ticket approvals with delegatee, approval_level_status, response_time, first_responder_id, last_reminded_at information' do
            delegatee_user = add_test_agent
            base_resp = private_approval_microservice_base_response(user: @user).merge(delegatee_id: delegatee_user.id, last_reminded_at: Time.now.utc.iso8601)
            base_resp[:response_details].merge!(response_time: Time.now.utc.iso8601, first_responder_id: @user.id)
            mocked_response_hash = private_list_approvals_microservice_response(response: base_resp)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
            get :index, params: controller_params(ticket_id: @ticket.display_id, type: 'helpdesk_tickets')[:params]
            assert_response(200)
            validate_json_schema(:private_list_approvals, JSON.parse(response.body))
          end

          it 'Should list ticket approvals without any issues when user information is not available' do
            new_user = add_test_agent
            delegatee_user = add_test_agent
            base_resp = private_approval_microservice_base_response(user: new_user).merge(delegatee_id: delegatee_user.id, last_reminded_at: Time.now.utc.iso8601)
            base_resp[:response_details].merge!(response_time: Time.now.utc.iso8601, first_responder_id: @user.id)
            mocked_response_hash = private_list_approvals_microservice_response(response: base_resp)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            new_user.delete
            delegatee_user.delete
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
            get :index, params: controller_params(ticket_id: @ticket.display_id, type: 'helpdesk_tickets')[:params]
            assert_response(200)
            validate_json_schema(:private_list_approvals, JSON.parse(response.body))
          end

          it 'should get approvals for archived ticket' do
            allow(Config).to receive(:archival).and_return(Config.new({ config: { archive_ticket_after: 0 }}))
            allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
            test_tkt = create_ticket({ ticket_type: 'Service Request', status: 5 })
            stub_archived_lego_record
            allow_any_instance_of(Lego::ArchivedRecord).to receive(:id).and_return(Faker::Lorem.characters(number: 6))
            allow_any_instance_of(Lego::ArchivedRecord).to receive(:save).and_return(true)
            allow_any_instance_of(Lego::ArchivedRecord).to receive(:delete).and_return(true)
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
            Archive::TicketWorker.new.perform(test_tkt.id)
            arch_ticket = Account.current.archived_tickets.find_by(ticket_id: test_tkt.id)
            expect(arch_ticket).not_to be_nil
            archival_object = Helpdesk::Archived::Ticket.get_sudo_archived_object(arch_ticket)
            allow(@controller).to receive(:fetch_parent_object).and_return(archival_object)
            mocked_response_hash = private_list_approvals_microservice_response(user: @user)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            get :index, params: controller_params(ticket_id: arch_ticket.display_id, type: 'helpdesk_tickets')[:params]
            assert_response(200)
            validate_json_schema(:private_list_approvals, JSON.parse(response.body))
          end
        end

        context 'Create approvals cases' do
          def rpc_name
            :CreateApproval
          end

          it 'Should render create ticket approval response without delegatee information' do
            mocked_response_hash = private_create_approval_microservice_response(user: @user)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
            req_payload = create_approval_payload(@user.id).merge(email_content: 'This is a test email content')
            post :create, params: construct_params({ ticket_id: @ticket.display_id, type: 'helpdesk_tickets' }, req_payload)[:params]
            assert_response(200)
            validate_json_schema(:private_create_approval, JSON.parse(response.body))
          end

          it 'Should render create ticket approval response with delegatee information, approval_level_status, response_time, first_responder_id, last_reminded_at information' do
            delegatee_user = add_test_agent
            base_resp = private_approval_microservice_base_response(user: @user).merge(delegatee_id: delegatee_user.id, last_reminded_at: Time.now.utc.iso8601)
            base_resp[:response_details].merge!(response_time: Time.now.utc.iso8601, first_responder_id: @user.id)
            mocked_response_hash = private_create_approval_microservice_response(response: base_resp)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
            req_payload = create_approval_payload(@user.id).merge(email_content: 'This is a test email content')
            post :create, params: construct_params({ ticket_id: @ticket.display_id, type: 'helpdesk_tickets' }, req_payload)[:params]
            assert_response(200)
            validate_json_schema(:private_create_approval, JSON.parse(response.body))
          end

          it 'Should render create ticket approval response without any issues when user information is not available' do
            new_user = add_test_agent
            delegatee_user = add_test_agent
            base_resp = private_approval_microservice_base_response(user: new_user).merge(delegatee_id: delegatee_user.id, last_reminded_at: Time.now.utc.iso8601)
            base_resp[:response_details].merge!(response_time: Time.now.utc.iso8601, first_responder_id: @user.id)
            mocked_response_hash = private_create_approval_microservice_response(response: base_resp)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            new_user.delete
            delegatee_user.delete
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
            req_payload = create_approval_payload(@user.id).merge(email_content: 'This is a test email content')
            post :create, params: construct_params({ ticket_id: @ticket.display_id, type: 'helpdesk_tickets' }, req_payload)[:params]
            assert_response(200)
            validate_json_schema(:private_create_approval, JSON.parse(response.body))
          end

          it 'Should throw error when ticket is archived' do
            allow(Config).to receive(:archival).and_return(Config.new({ config: { archive_ticket_after: 0 }}))
            allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
            test_tkt = create_ticket({ ticket_type: 'Service Request', status: 5 })
            stub_archived_lego_record
            allow_any_instance_of(Lego::ArchivedRecord).to receive(:id).and_return(Faker::Lorem.characters(number: 6))
            allow_any_instance_of(Lego::ArchivedRecord).to receive(:save).and_return(true)
            allow_any_instance_of(Lego::ArchivedRecord).to receive(:delete).and_return(true)
            Archive::TicketWorker.new.perform(test_tkt.id)
            arch_ticket = Account.current.archived_tickets.find_by(ticket_id: test_tkt.id)
            expect(arch_ticket).not_to be_nil
            archival_object = Helpdesk::Archived::Ticket.get_sudo_archived_object(arch_ticket)
            allow(@controller).to receive(:fetch_parent_ticket).and_return(nil)
            allow(Helpdesk::Archived::Ticket).to receive(:load_archived_associations).and_return(archival_object)
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
            req_payload = create_approval_payload(@user.id).merge(email_content: 'This is a test email content')
            post :create, params: construct_params({ ticket_id: test_tkt.display_id, type: 'helpdesk_tickets' }, req_payload)[:params]
            assert_response(403)
            expect(parsed_response['message']).to eq("You can't perform this action on an archived ticket")
          end
        end

        context 'Cancel approval cases' do
          def rpc_name
            Account.current.parallel_approvals? ? :CancelApprovalV2 : :CancelApproval
          end

          it 'Should render cancel ticket approval response without delegatee information' do
            mocked_response_hash = private_cancel_approval_microservice_response(user: @user)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
            allow_any_instance_of(Account).to receive(:features_included?).with(:delegate_approvals).and_return(false)
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
            put :cancel, params: controller_params(id: 1, ticket_id: @ticket.display_id, type: 'helpdesk_tickets')[:params]
            assert_response(200)
            validate_json_schema(:private_cancel_approval, JSON.parse(response.body))
          end

          it 'Should render cancel ticket approval response with delegate, approval_level_status, response_time, first_responder_id, last_reminded_at information' do
            delegatee_user = add_test_agent
            base_resp = private_approval_microservice_base_response(user: @user).merge(delegatee_id: delegatee_user.id, last_reminded_at: Time.now.utc.iso8601)
            base_resp[:response_details].merge!(response_time: Time.now.utc.iso8601, first_responder_id: @user.id)
            mocked_response_hash = private_cancel_approval_microservice_response(response: base_resp)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
            put :cancel, params: controller_params(id: 1, ticket_id: @ticket.display_id, type: 'helpdesk_tickets')[:params]
            assert_response(200)
            validate_json_schema(:private_cancel_approval, JSON.parse(response.body))
          end

          it 'Should render cancel ticket approval response without any issues when user information is not available' do
            new_user = add_test_agent
            delegatee_user = add_test_agent
            base_resp = private_approval_microservice_base_response(user: new_user).merge(delegatee_id: delegatee_user.id, last_reminded_at: Time.now.utc.iso8601)
            base_resp[:response_details].merge!(response_time: Time.now.utc.iso8601, first_responder_id: @user.id)
            mocked_response_hash = private_cancel_approval_microservice_response(response: base_resp)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            new_user.delete
            delegatee_user.delete
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
            put :cancel, params: controller_params(id: 1, ticket_id: @ticket.display_id, type: 'helpdesk_tickets')[:params]
            assert_response(200)
            validate_json_schema(:private_cancel_approval, JSON.parse(response.body))
          end

          it 'Should render cancel ticket approval response with chain info when parallel_approvals flag is enabled' do
            allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
            mocked_response_hash = private_approval_chain_microservice_response(user: @user)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
            put :cancel, params: controller_params(id: 1, ticket_id: @ticket.display_id, type: 'helpdesk_tickets')[:params]
            assert_response(200)
            validate_json_schema(:private_approval_v2, JSON.parse(response.body))
          end

          it 'should not allow the user to cancel the approvals if the user has access to cancel_ticket_approvals in one workspace but not other' do
            workspace = Workspace.primary_workspace
            workspace2 = create_workspace({})
            allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
            role = create_role(name: Faker::Name.name, privilege_list: (%w[manage_tickets]))
            role2 = create_role(name: Faker::Name.name, privilege_list: (%w[manage_tickets cancel_ticket_approvals]))
            test_agent = add_test_esm_agent(@account, workspace_info: ([
              { workspace_id: workspace.display_id, roles: ([{ role_id: role.id, scope: 0 }]) },
              { workspace_id: workspace2.display_id, roles: ([{ role_id: role2.id, scope: 0 }]) }
            ]))
            login_as(test_agent)
            test_tkt = create_ticket({ ticket_type: TicketConstants::SERVICE_REQUEST, workspace_id: workspace.display_id })
            approval = create_approval({ approvable_id: test_tkt.id, member_id: test_agent.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approvable_type: 'Helpdesk::Ticket' })
            put :cancel, params: controller_params(id: approval.id, ticket_id: test_tkt.display_id, type: 'helpdesk_tickets')[:params]
            assert_response(403)
          end
        end

        context 'Update approval cases' do
          def rpc_name
            :UpdateApprovalV2
          end

          it 'Should render update ticket approval response with chain info when parallel_approvals flag is enabled' do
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

          it 'Should allow update action when private_update_api? is true even if user_can_view_approval_list? is false' do
            allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(private_approval_chain_microservice_response(user: @user), client_output_class))
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:user_can_view_approval_list?).and_return(false)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
            put :update, params: construct_params(ticket_id: @ticket.display_id, approval_status: 1, remark: 'Approved', id: 1)[:params]
            assert_response(200)
            validate_json_schema(:private_approval_v2, JSON.parse(response.body))
          end

          it 'Should allow update action when private_update_api? is true even if verify_ticket_permission returns false' do
            allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(private_approval_chain_microservice_response(user: @user), client_output_class))
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:verify_ticket_permission).and_return(false)
            allow(@controller).to receive(:user_can_view_approval_list?).and_return(false)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
            put :update, params: construct_params(ticket_id: @ticket.display_id, approval_status: 1, remark: 'Approved', id: 1)[:params]
            assert_response(200)
            validate_json_schema(:private_approval_v2, JSON.parse(response.body))
          end

          it 'Should call check_permission? which returns true when private_update_api? is true' do
            allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(private_approval_chain_microservice_response(user: @user), client_output_class))
            allow(@controller).to receive(:is_native_mobile?).and_return(false)
            allow(@controller).to receive(:user_can_view_approval_list?).and_return(false)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
            expect(@controller).to receive(:check_permission?).and_call_original
            put :update, params: construct_params(ticket_id: @ticket.display_id, approval_status: 1, remark: 'Approved', id: 1)[:params]
            assert_response(200)
          end
        end

        context 'Query approval cases - parallel_approvals' do
          before(:each) do
            allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
          end

          def rpc_name
            :FilterMultipleApproval
          end

          it 'Should render response for query_approval endpoint when there is a approval for the logged in user' do
            logged_in_user = add_test_agent
            allow(@controller).to receive(:current_user).and_return(logged_in_user)
            allow(@controller).to receive(:api_current_user).and_return(logged_in_user)
            allow(@controller).to receive(:view_ticket_permission?).and_return(true)
            ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST), responder_id: logged_in_user.id)
            approvals_list = []
            approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: ticket.id, approvable_type: ticket.class.name})
            mocked_response_hash = scoped_approvals_microservice_list_response(list_response: approvals_list)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            get :query_approval, params: controller_params(ticket_id: ticket.display_id, type: 'helpdesk_tickets')[:params], format: :json
            assert_response(200)
            result = JSON.parse(response.body)
            expect(result['approvals'].count).to eq(mocked_response_hash[:approvals].count)
          end

          it 'Should render empty response for query_approval endpoint when there is no approval for the logged in user' do
            logged_in_user = add_test_agent
            allow(@controller).to receive(:current_user).and_return(logged_in_user)
            allow(@controller).to receive(:api_current_user).and_return(logged_in_user)
            allow(@controller).to receive(:view_ticket_permission?).and_return(true)
            ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST), responder_id: logged_in_user.id)
            mocked_response_hash = scoped_approvals_microservice_list_response(list_response: [])
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            get :query_approval, params: controller_params(ticket_id: ticket.display_id, type: 'helpdesk_tickets')[:params], format: :json
            assert_response(200)
            result = JSON.parse(response.body)
            expect(result).to be_blank
          end

          it 'Should render empty response for query_approval endpoint when there is an error in microservice' do
            logged_in_user = add_test_agent
            allow(@controller).to receive(:current_user).and_return(logged_in_user)
            allow(@controller).to receive(:api_current_user).and_return(logged_in_user)
            allow(@controller).to receive(:view_ticket_permission?).and_return(true)
            ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST), responder_id: logged_in_user.id)
            error = GRPC::BadStatus.new(GRPC::Core::StatusCodes::NOT_FOUND, 'Account not found', { 'error_attribute' => 'Account not found' })
            GrpcMock.stub_request(rpc_endpoint).to_raise(error)
            get :query_approval, params: controller_params(ticket_id: ticket.display_id, type: 'helpdesk_tickets')[:params], format: :json
            assert_response(200)
            result = JSON.parse(response.body)
            expect(result).to be_blank
          end

          it 'should render empty hash response' do
            logged_in_user = add_test_agent
            allow(controller).to receive(:is_assumed_user?).and_return(true)
            ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST), responder_id: logged_in_user.id)
            expect(controller).not_to receive(:render_view)
            get :query_approval, params: controller_params(ticket_id: ticket.display_id, type: 'helpdesk_tickets')[:params], format: :json
            expect(JSON.parse(response.body)).to be_blank
            assert_response(200)
          end
        end

        context 'Send Reminder cases' do
          def rpc_name
            :SendReminder
          end

          it 'Should send reminder' do
            logged_in_user = add_test_agent
            allow(@controller).to receive(:current_user).and_return(logged_in_user)
            allow(@controller).to receive(:api_current_user).and_return(logged_in_user)
            allow(@controller).to receive(:view_ticket_permission?).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            base_response = private_approval_microservice_base_response(user: @user)
            mocked_response_hash = approval_private_send_reminder_response(response: base_response)
            GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
            allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
            allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
            ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST), responder_id: logged_in_user.id)
            approval = create_approval(approvable_id: ticket.id, member_id: @user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approval_type: 3)
            put :resend, params: controller_params(id: approval.id, ticket_id: ticket.display_id, type: 'helpdesk_tickets')[:params], format: :json
            assert_response(200)
            validate_json_schema(:private_show_approval, JSON.parse(response.body))
          end

          it 'Should send reminder failure case' do
            logged_in_user = add_test_agent
            allow(@controller).to receive(:current_user).and_return(logged_in_user)
            allow(@controller).to receive(:api_current_user).and_return(logged_in_user)
            allow(@controller).to receive(:view_ticket_permission?).and_return(true)
            allow(@controller).to receive(:allowed_to_access?).and_return(true)
            grpc_response = GrpcHelper.render_as_grpc_object({ }, client_output_class)
            allow(grpc_response).to receive(:success?).and_return(false)
            GrpcMock.stub_request(rpc_endpoint).to_return(grpc_response)
            allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
            allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
            ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST), responder_id: logged_in_user.id)
            approval = create_approval(approvable_id: ticket.id, member_id: @user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approval_type: 3)
            put :resend, params: controller_params(id: approval.id, ticket_id: ticket.display_id, type: 'helpdesk_tickets')[:params], format: :json
            assert_response(500)
          end
        end

        context 'members of groups and requester groups' do

          def rpc_name
            :FilterMultipleApproval
          end

          context 'Requester group members' do

            it 'Should fetch group members with required information', testID: %w(61715974 61715985) do
              stub_private_api
              ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
              logged_in_user = add_test_agent
              group = create_group_with_agents(@account, {name: 'Group Test', agent_list: [@agent.id, logged_in_user.id]})
              allow(@controller).to receive(:current_user).and_return(logged_in_user)
              allow(@controller).to receive(:api_current_user).and_return(logged_in_user)
              allow(@controller).to receive(:view_ticket_permission?).and_return(true)
              allow(@controller).to receive(:allowed_to_access?).and_return(true)
              allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
              allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
              approvals_list = []
              approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: ticket.display_id, approvable_type: ticket.class.name, member_id: logged_in_user.id })
              mocked_response_hash = scoped_approvals_microservice_list_response(list_response: approvals_list)
              GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
              get :group_members, params: controller_params(ticket_id: ticket.display_id, type: 'tickets', group_id: group.id, approval_group_id: 2)[:params], format: :json
              assert_response(200)
            ensure
              stub_public_api
            end

            it 'when approval_group_id query params is not available', testID: %w(61715974 61715985) do
              stub_private_api
              ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
              logged_in_user = add_test_agent
              group = create_group_with_agents(@account, {name: 'Group Test', agent_list: [@agent.id, logged_in_user.id]})
              allow(@controller).to receive(:current_user).and_return(logged_in_user)
              allow(@controller).to receive(:api_current_user).and_return(logged_in_user)
              allow(@controller).to receive(:view_ticket_permission?).and_return(true)
              allow(@controller).to receive(:allowed_to_access?).and_return(true)
              allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
              allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
              approvals_list = []
              approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: ticket.display_id, approvable_type: ticket.class.name, member_id: logged_in_user.id })
              mocked_response_hash = scoped_approvals_microservice_list_response(list_response: approvals_list)
              GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
              get :group_members, params: controller_params(ticket_id: ticket.display_id, type: 'tickets', group_id: group.id)[:params], format: :json
              assert_response(200)
            ensure
              stub_public_api
            end

            it 'when approvals of ticket are not in requested state', testID: %w(61715974 61715985) do
              stub_private_api
              ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
              logged_in_user = add_test_agent
              group = create_group_with_agents(@account, {name: 'Group Test', agent_list: [@agent.id, logged_in_user.id]})
              allow(@controller).to receive(:current_user).and_return(logged_in_user)
              allow(@controller).to receive(:api_current_user).and_return(logged_in_user)
              allow(@controller).to receive(:view_ticket_permission?).and_return(true)
              allow(@controller).to receive(:allowed_to_access?).and_return(true)
              allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
              allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
              approvals_list = []
              approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: ticket.display_id, approvable_type: ticket.class.name, member_id: logged_in_user.id, approval_status: 1 })
              mocked_response_hash = scoped_approvals_microservice_list_response(list_response: approvals_list)
              GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
              get :group_members, params: controller_params(ticket_id: ticket.display_id, type: 'tickets', group_id: group.id, approval_group_id: 2)[:params], format: :json
              assert_response(200)
            ensure
              stub_public_api
            end

            it 'when approval service call fails to fetch approvals', testID: %w(61715974 61715985) do
              stub_private_api
              ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
              logged_in_user = add_test_agent
              group = create_group_with_agents(@account, {name: 'Group Test', agent_list: [@agent.id, logged_in_user.id]})
              allow(@controller).to receive(:current_user).and_return(logged_in_user)
              allow(@controller).to receive(:api_current_user).and_return(logged_in_user)
              allow(@controller).to receive(:view_ticket_permission?).and_return(true)
              allow(@controller).to receive(:allowed_to_access?).and_return(true)
              allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
              allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
              approvals_list = []
              approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: ticket.display_id, approvable_type: ticket.class.name, member_id: logged_in_user.id, approval_status: 1 })
              grpc_response = GrpcHelper.render_as_grpc_object({ }, client_output_class)
              allow(grpc_response).to receive(:success?).and_return(false)
              GrpcMock.stub_request(rpc_endpoint).to_return(grpc_response)
              get :group_members, params: controller_params(ticket_id: ticket.display_id, type: 'tickets', group_id: group.id, approval_group_id: 2)[:params], format: :json
              assert_response(200)
            ensure
              stub_public_api
            end

            it 'when approval_group_id query params is not available', testID: %w(61715974 61715985) do
              stub_private_api
              ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
              logged_in_user = add_test_agent
              group = create_group_with_agents(@account, {name: 'Group Test', agent_list: [@agent.id, logged_in_user.id]})
              allow(@controller).to receive(:current_user).and_return(logged_in_user)
              allow(@controller).to receive(:api_current_user).and_return(logged_in_user)
              allow(@controller).to receive(:view_ticket_permission?).and_return(true)
              allow(@controller).to receive(:allowed_to_access?).and_return(true)
              allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
              allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
              approvals_list = []
              approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: ticket.display_id, approvable_type: ticket.class.name, member_id: logged_in_user.id })
              mocked_response_hash = scoped_approvals_microservice_list_response(list_response: approvals_list)
              GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
              get :group_members, params: controller_params(ticket_id: ticket.display_id, type: 'tickets', group_id: group.id)[:params], format: :json
              assert_response(200)
            ensure
              stub_public_api
            end

            it 'when group id is invalid should throw error', testID: %w(61715974 61715985) do
              stub_private_api
              ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
              logged_in_user = add_test_agent
              group = create_group_with_agents(@account, {name: 'Group Test', agent_list: [@agent.id, logged_in_user.id]})
              allow(@controller).to receive(:current_user).and_return(logged_in_user)
              allow(@controller).to receive(:api_current_user).and_return(logged_in_user)
              allow(@controller).to receive(:view_ticket_permission?).and_return(true)
              allow(@controller).to receive(:allowed_to_access?).and_return(true)
              allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
              allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
              approvals_list = []
              approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: ticket.display_id, approvable_type: ticket.class.name, member_id: logged_in_user.id })
              mocked_response_hash = scoped_approvals_microservice_list_response(list_response: approvals_list)
              GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
              get :group_members, params: controller_params(ticket_id: ticket.display_id, type: 'tickets', group_id: (group.id + 100))[:params], format: :json
              assert_response(400)
            ensure
              stub_public_api
            end

            it 'when valid params are not passed', testID: %w(61715974 61715985) do
              stub_private_api
              ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
              logged_in_user = add_test_agent
              allow(@controller).to receive(:current_user).and_return(logged_in_user)
              allow(@controller).to receive(:api_current_user).and_return(logged_in_user)
              allow(@controller).to receive(:view_ticket_permission?).and_return(true)
              allow(@controller).to receive(:allowed_to_access?).and_return(true)
              allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
              allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
              approvals_list = []
              approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: ticket.display_id, approvable_type: ticket.class.name, member_id: logged_in_user.id })
              mocked_response_hash = scoped_approvals_microservice_list_response(list_response: approvals_list)
              GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
              get :group_members, params: controller_params(ticket_id: ticket.display_id, type: 'tickets', group_id: ' ')[:params], format: :json
              assert_response(400)
            ensure
              stub_public_api
            end
          end

          context 'Requester group members' do

            it 'Should fetch requester group members with required information', testID: %w(61715975 61715986) do
              stub_private_api
              ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
              logged_in_user = add_test_agent
              req_group = create_requester_group(@account)
              requester = add_new_user(@account, {requester_group_ids: req_group.id})
              allow(@controller).to receive(:current_user).and_return(logged_in_user)
              allow(@controller).to receive(:api_current_user).and_return(logged_in_user)
              allow(@controller).to receive(:view_ticket_permission?).and_return(true)
              allow(@controller).to receive(:allowed_to_access?).and_return(true)
              allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
              allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
              approvals_list = []
              approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: ticket.display_id, approvable_type: ticket.class.name, member_id: requester.id })
              mocked_response_hash = scoped_approvals_microservice_list_response(list_response: approvals_list)
              GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
              get :requester_group_members, params: controller_params(ticket_id: ticket.display_id, type: 'tickets', requester_group_id: req_group.id, approval_group_id: 2)[:params], format: :json
              assert_response(200)
            ensure
              stub_public_api
            end

            it 'when approval_group_id query params is not available', testID: %w(61715975 61715986) do
              stub_private_api
              ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
              logged_in_user = add_test_agent
              req_group = create_requester_group(@account)
              allow(@controller).to receive(:current_user).and_return(logged_in_user)
              allow(@controller).to receive(:api_current_user).and_return(logged_in_user)
              allow(@controller).to receive(:view_ticket_permission?).and_return(true)
              allow(@controller).to receive(:allowed_to_access?).and_return(true)
              allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
              allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
              get :requester_group_members, params: controller_params(ticket_id: ticket.display_id, type: 'tickets', requester_group_id: req_group.id)[:params], format: :json
              assert_response(200)
            ensure
              stub_public_api
            end

            it 'when requester group id is invalid should throw error', testID: %w(61715975 61715986) do
              stub_private_api
              ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
              logged_in_user = add_test_agent
              req_group = create_requester_group(@account)
              allow(@controller).to receive(:current_user).and_return(logged_in_user)
              allow(@controller).to receive(:api_current_user).and_return(logged_in_user)
              allow(@controller).to receive(:view_ticket_permission?).and_return(true)
              allow(@controller).to receive(:allowed_to_access?).and_return(true)
              allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
              allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
              get :requester_group_members, params: controller_params(ticket_id: ticket.display_id, type: 'tickets', requester_group_id: (req_group.id + 100))[:params], format: :json
              assert_response(400)
            ensure
              stub_public_api
            end
          end
        end

        context 'Approval content' do
          it 'approval content should return access denied error when flag is enabled' do
            allow_any_instance_of(Itil::Approval).to receive(:can_be_approved_by?).and_return(false)
            allow_any_instance_of(Itil::ApiApprovalsController).to receive(:check_permission?).and_return(false)
            stub_private_api
            get :approval_content, params: controller_params(ticket_id: @ticket.display_id, id: Faker::Number.number(digits: 10))[:params]
            assert_response(403)
            expect(parsed_response).to eq({ 'message' => 'Refresh the page to access approval content' })
          end
        end
      end
    end

    private

    def stub_related_methods(user)
      allow_any_instance_of(User).to receive(:is_admin?).and_return(false)
      allow_any_instance_of(User).to receive(:is_account_admin?).and_return(false)
      allow_any_instance_of(Itil::ApiApprovalsController).to receive(:current_user).and_return(user)
    end
    def create_multi_approvals(user, ticket)
      create_approval(delegatee_id: user.id, approvable_id: ticket.id, member_id: user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
      create_approval(approvable_id: ticket.id, member_id: @account.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
    end

    def create_single_approval(user, ticket)
      create_approval(delegatee_id: user.id, approvable_id: ticket.id, member_id: user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
    end
  end
end

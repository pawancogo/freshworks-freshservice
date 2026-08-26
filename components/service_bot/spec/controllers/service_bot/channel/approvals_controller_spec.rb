# frozen_string_literal: true
require 'spec_helper'
module ServiceBot::Channel
  RSpec.describe ApprovalsController, type: :controller, v2_controller: true do
    routes { ServiceBot::Engine.routes }
    include JsonPattern
    include ::ServiceBot::AuthHelper
    include ::ServiceBot::ServiceBotHelper
    include ::Ticket::TicketsTestHelper
    include UsersTestHelper
    include ::Itil::ApprovalsMicroserviceHelper
    before do
      setup
      stub_private_api
      @controller.request.env["HTTP_AUTHORIZATION"] = auth_token
      @index_keys = %w[helpdesk_agent privilege approvals]
    end
    def request_params
      { version: "_", format: :json }
    end

    def create_approval(id, member_id, status)
      parameters = { approvable_id: id, member_id: member_id, delegatee_id: User.first.id, token: Faker::Lorem.sentence, deleted: false, remark: Faker::Lorem.paragraph, approval_status: status, approvable_type: "Helpdesk::Ticket" }
      FactoryBot.create(:itil_approvals, parameters)
    end
    it "approvals index" do
      allow_any_instance_of(Itil::Approval).to receive(:portal_host).and_return(@account.main_portal.host)
      user = agent_with_manage_ticket_privilege
      ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
      approval = create_approval(ticket.id, user.id, Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
      set_run_as_user(user.email)
      get(:index, controller_params)
      response_body = JSON.parse(response.body)
      expect(response_body.keys).to be_truthy
      assert_response(:ok)

    end
    it "approval show" do
      user = agent_with_manage_ticket_privilege
      ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
      approval = create_approval(ticket.id, user.id, Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
      set_run_as_user(user.email)
      get(:show, controller_params(id: approval.id))
      assert_response(200)
      match_json(Itil::ApprovalBlueprint.render_as_hash(approval, view: :service_bot_approval_show, root: :approval).merge(domain: Account.current.main_portal.host))
    end
    it "approval show success when no privilege" do
      user = agent_with_no_privilege
      ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
      approval = create_approval(ticket.id, user.id, Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
      set_run_as_user(user.email)
      get(:show, controller_params(id: approval.id))
      assert_response(200)
      match_json(Itil::ApprovalBlueprint.render_as_hash(approval, view: :service_bot_approval_show, root: :approval).merge(domain: Account.current.main_portal.host))
    end
    it "approval requester scope" do
      user = user_requester_scope
      ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
      approval = create_approval(ticket.id, user.id, Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
      set_run_as_user(user.email)
      get(:show, controller_params(id: approval.id))
      assert_response(200)
      match_json(Itil::ApprovalBlueprint.render_as_hash(approval, view: :service_bot_approval_show, root: :approval).merge(domain: Account.current.main_portal.host))
    end
    it "approval show invalid id" do
      user = agent_with_manage_ticket_privilege
      set_run_as_user(user.email)
      get(:show, construct_params(id: 99999999))
      assert_response(404)
    end
    it "approval not found" do
      user_1 = agent_with_manage_ticket_privilege
      user_2 = agent_with_manage_ticket_privilege
      ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
      approval = create_approval(ticket.id, user_1.id, Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
      set_run_as_user(user_2.email)
      get(:show, controller_params(id: approval.id))
      assert_response(404)
    end

    context 'when approvals_writes_to_service is enabled' do
      before(:each) do
        allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      end

      it 'approvals index from service' do
        user = agent_with_manage_ticket_privilege
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        set_run_as_user(user.email)
        base_resp = scoped_approvals_microservice_base_response(options: { approvable_id: ticket.id, member_id: user.id, user_id: user.id, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested] })
        approval_record = ::Approval::Record::Base.call(response: base_resp)
        allow_any_instance_of(ServiceBot::Approval::ServiceHandler).to receive(:pending_approvals_with_meta).and_return({ approvals: [approval_record], meta: {} })
        get(:index, controller_params)
        response_body = JSON.parse(response.body)
        expect(response_body.keys).to be_truthy
        assert_response(:ok)
      end

      it 'approval show from service' do
        user = agent_with_manage_ticket_privilege
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        set_run_as_user(user.email)
        base_resp = scoped_approvals_microservice_base_response(options: { approvable_id: ticket.id, member_id: user.id, user_id: user.id, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested] })
        approval_record = ::Approval::Record::Base.call(response: base_resp)
        allow_any_instance_of(ServiceBot::Approval::ServiceHandler).to receive(:approval).and_return(approval_record)
        get(:show, controller_params(id: approval_record.id))
        assert_response(200)
      end

      it 'approval show not found from service' do
        user = agent_with_manage_ticket_privilege
        set_run_as_user(user.email)
        allow_any_instance_of(ServiceBot::Approval::ServiceHandler).to receive(:approval).and_return(nil)
        get(:show, controller_params(id: 99999))
        assert_response(404)
      end
    end
  end
end

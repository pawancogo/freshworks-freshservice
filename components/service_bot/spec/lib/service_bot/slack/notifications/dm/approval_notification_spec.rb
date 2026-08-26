# frozen_string_literal: false
require 'spec_helper'
require_relative './approval_notification_helper.rb'

RSpec.describe ServiceBot::Slack::Notifications::Dm::ApprovalNotification do
  include ApprovalNotificationHelper
  include RolesHelper
  include ::Itil::ApprovalsMicroserviceHelper

  let(:obj) { described_class }

  before { @agent.make_current }
  before_all do
    manage_user_role = create_role(name: Faker::Name.name, privilege_list: %w(manage_tickets reply_ticket view_admin create_changes edit_changes))
    @agent = add_test_agent(@account, role: manage_user_role.id)
    @account.main_portal_from_cache.make_current
  end

  describe '#approval_notification' do
    context 'when ticket type is Helpdesk::Ticket' do
      it 'sends approval card with @user_handle with user handle is present' do
        @agent.make_current
        allow_any_instance_of(ServiceBot::Slack::UserInfo).to receive(:call).and_return({ user_handle: "@test_user" })
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        allow_any_instance_of(Account).to receive(:slack_context_enhancement_in_ticket_view?).and_return(false)
        current_approval = create_approval_helpdesk_ticket
        approver = Account.current.users.find_by(id: current_approval.member_id)
        send_notification = obj.new(params: { object_id: current_approval.id, options: { approver_id: approver.id } })
        expect(send_notification.send(:payload)).to eq(expected_payload(params: { response_type: :response_helpdesk_ticket, approval: current_approval }))
        send_notification.call
      end

      it 'sends approval card with @user_handle with user handle is not present' do
        @agent.make_current
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        allow_any_instance_of(Account).to receive(:slack_context_enhancement_in_ticket_view?).and_return(false)
        current_approval = create_approval_helpdesk_ticket
        approver = Account.current.users.find_by(id: current_approval.member_id)
        send_notification = obj.new(params: { object_id: current_approval.id, options: { approver_id: approver.id } })
        expect(send_notification.send(:payload)).to eq(expected_payload(params: { response_type: :response_helpdesk_ticket_with_user_name, approval: current_approval }))
        send_notification.call
      end

      it 'sends approval card without approve and reject button if approval is not in requested state' do
        @agent.make_current
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        allow_any_instance_of(Account).to receive(:slack_context_enhancement_in_ticket_view?).and_return(false)
        ticket = create_ticket(ticket_type: 'Service Request')
        current_approval = create_service_request_approval(approvable: ticket, member_id: add_new_user(@account).id, status: 2)
        approver = Account.current.users.find_by(id: current_approval.member_id)
        send_notification = obj.new(params: { object_id: current_approval.id, options: { approver_id: approver.id } })
        expect(send_notification.send(:payload)).to eq(expected_payload(params: { response_type: :response_helpdesk_ticket_completed_approval, approval: current_approval }))
        send_notification.call
      end
    end

    context 'when workspace_id is not present' do
      it 'post to workspace_id' do
        @agent.make_current
        allow_any_instance_of(ServiceBot::Slack::UserInfo).to receive(:call).and_return({ user_handle: "@test_user" })
        allow_any_instance_of(Account).to receive(:slack_context_enhancement_in_ticket_view?).and_return(false)
        current_approval = create_approval_helpdesk_ticket
        approver = Account.current.users.find_by(id: current_approval.member_id)
        send_notification = obj.new(params: { object_id: current_approval.id, options: { approver_id: approver.id , workspace_id: 'ABCD1234'} })
        expect(send_notification.send(:payload)[:realm_workspace_id]).to eq('ABCD1234')
      end
    end

    context 'when workspace_id is present' do
      it 'post to fallback_workspace_id' do
        @agent.make_current
        allow_any_instance_of(ServiceBot::Slack::UserInfo).to receive(:call).and_return({ user_handle: "@test_user" })
        allow_any_instance_of(Account).to receive(:slack_context_enhancement_in_ticket_view?).and_return(false)
        current_approval = create_approval_helpdesk_ticket
        approver = Account.current.users.find_by(id: current_approval.member_id)
        workspace_double = double(remote_integratable_id: "FALLBACK_ID_1234")
        workspace_service = instance_double(ServiceBot::Slack::WorkspacesService, workspaces: [workspace_double])
        allow(ServiceBot::Slack::WorkspacesService).to receive(:new).with(params: { user_email: approver.email }).and_return(workspace_service)
        send_notification = obj.new(params: { object_id: current_approval.id, options: { approver_id: approver.id } })
        expect(send_notification.send(:payload)[:realm_workspace_id]).to eq('FALLBACK_ID_1234')
      end
    end
  end

  context 'when ticket type is Itil::Change' do
    context 'sends approval card with @user_handle when user handle is present' do
      it 'planned start date, end date is without year for the current year' do
        @agent.make_current
        allow(@agent).to receive(:has_change_permission?).and_return(true)
        allow_any_instance_of(ServiceBot::Slack::UserInfo).to receive(:call).and_return({ user_handle: "@test_user" })
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        allow_any_instance_of(ServiceBot::Actions::ButtonsHelper).to receive(:show_approval_approval_status?).and_return(false)

        current_approval = create_approval_itil_change
        approver = Account.current.users.find_by(id: current_approval.member_id)
        send_notification = obj.new(params: { object_id: current_approval.id, options: { approver_id: approver.id } })
        expect(send_notification.send(:payload)).to eq(expected_payload(params: { response_type: :response_itil_change, approval: current_approval }))
        send_notification.call
      end

      context 'change reply access fails' do
        it 'it will not include change reply button' do
          @agent.make_current
          allow_any_instance_of(ServiceBot::Slack::UserInfo).to receive(:call).and_return({ user_handle: "@test_user" })
          expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
          allow_any_instance_of(ServiceBot::Actions::ButtonsHelper).to receive(:show_approval_approval_status?).and_return(false)
          allow_any_instance_of(ServiceBot::Actions::ButtonsHelper).to receive(:agent_change_access?).and_return(false)
          current_approval = create_approval_itil_change
          approver = Account.current.users.find_by(id: current_approval.member_id)
          send_notification = obj.new(params: { object_id: current_approval.id, options: { approver_id: approver.id } })
          expect(send_notification.send(:buttons)[-1][:action_id].equal?("FS_SERVICE_BOT_SLACK_OPEN_CHANGE_REPLY_MODAL_IN_DM")).to eq(false)
          send_notification.call
        end
      end

      it 'planned start date, end date is with year for any year other than current year' do
        @agent.make_current
        allow(@agent).to receive(:has_change_permission?).and_return(true)
        allow_any_instance_of(ServiceBot::Slack::UserInfo).to receive(:call).and_return({ user_handle: "@test_user" })
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        allow_any_instance_of(ServiceBot::Actions::ButtonsHelper).to receive(:show_approval_approval_status?).and_return(false)
        current_approval = create_approval_itil_change(planned_start_date: (DateTime.now.next_year(2).utc), planned_end_date: (DateTime.now.next_year(2).utc))
        approver = Account.current.users.find_by(id: current_approval.member_id)
        send_notification = obj.new(params: { object_id: current_approval.id, options: { approver_id: approver.id } })
        expect(send_notification.send(:payload)).to eq(expected_payload(params: { response_type: :response_itil_change, approval: current_approval }))
        send_notification.call
      end
    end

    it 'sends approval card with @user_handle with user handle is not present' do
      @agent.make_current
      allow_any_instance_of(User).to receive(:has_change_permission?).and_return(true)
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      allow_any_instance_of(ServiceBot::Actions::ButtonsHelper).to receive(:show_approval_approval_status?).and_return(false)
      current_approval = create_approval_itil_change
      approver = Account.current.users.find_by(id: current_approval.member_id)
      send_notification = obj.new(params: { object_id: current_approval.id, options: { approver_id: approver.id } })
      expect(send_notification.send(:payload)).to eq(expected_payload(params: { response_type: :response_itil_change_with_user_name, approval: current_approval }))
      send_notification.call
    end

    it 'sends approval notification card for requester' do
      @requester = add_new_user(@account, { active: true }).make_current
      allow_any_instance_of(ServiceBot::Slack::UserInfo).to receive(:call).and_return({ user_handle: "@test_user" })
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      current_approval = create_approval_helpdesk_ticket
      approver = Account.current.users.find_by(id: current_approval.member_id)
      send_notification = obj.new(params: { object_id: current_approval.id, options: { approver_id: approver.id } })
      expect(send_notification.send(:payload)).to eq(expected_payload(params: { response_type: :requester_response_helpdesk_ticket, approval: current_approval }))
      send_notification.call
    end

    it 'when planned start date, end date is not present' do
      @agent.make_current
      allow(@agent).to receive(:has_change_permission?).and_return(true)
      allow_any_instance_of(ServiceBot::Slack::UserInfo).to receive(:call).and_return({ user_handle: "@test_user" })
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      allow_any_instance_of(ServiceBot::Actions::ButtonsHelper).to receive(:show_approval_approval_status?).and_return(false)
      current_approval = create_approval_itil_change_without_planned_dates
      approver = Account.current.users.find_by(id: current_approval.member_id)
      send_notification = obj.new(params: { object_id: current_approval.id, options: { approver_id: approver.id } })
      expect(send_notification.send(:payload)).to eq(expected_payload(params: { response_type: :response_itil_change_without_planned_dates, approval: current_approval }))
      send_notification.call
    end
  end

  context 'when context enhancements flag is enabled' do
    context 'when ticket type is Helpdesk::Ticket' do
      it 'sends approval card with catalog item custom fields' do
        @agent.make_current
        allow_any_instance_of(Catalog::Item).to receive(:icon_url).and_return("sample_url")
        allow_any_instance_of(Account).to receive(:slack_context_enhancement_in_ticket_view?).and_return(true)
        allow_any_instance_of(ServiceBot::Slack::UserInfo).to receive(:call).and_return({ user_handle: "@test_user" })
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        current_approval = create_approval_helpdesk_ticket_with_custom_fields
        approver = Account.current.users.find_by(id: current_approval.member_id)
        send_notification = obj.new(params: { object_id: current_approval.id, options: { approver_id: approver.id } })
        expect(send_notification.send(:payload)).to eq(expected_payload(params: { response_type: :response_helpdesk_ticket_with_custom_fields, approval: current_approval }))
        send_notification.call
      end

      it 'sends approval card without other details section when custom fields are not present' do
        @agent.make_current
        allow_any_instance_of(Catalog::Item).to receive(:icon_url).and_return("sample_url")
        allow_any_instance_of(Account).to receive(:slack_context_enhancement_in_ticket_view?).and_return(true)
        allow_any_instance_of(ServiceBot::Slack::UserInfo).to receive(:call).and_return({ user_handle: "@test_user" })
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        current_approval = create_approval_helpdesk_ticket_with_requested_items
        approver = Account.current.users.find_by(id: current_approval.member_id)
        send_notification = obj.new(params: { object_id: current_approval.id, options: { approver_id: approver.id } })
        expect(send_notification.send(:payload)).to eq(expected_payload(params: { response_type: :response_helpdesk_ticket_with_requested_items, approval: current_approval }))
        send_notification.call
      end

      it 'sends approval card with approver name when user handle is not present' do
        @agent.make_current
        allow_any_instance_of(Catalog::Item).to receive(:icon_url).and_return("sample_url")
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        allow_any_instance_of(Account).to receive(:slack_context_enhancement_in_ticket_view?).and_return(true)
        current_approval = create_approval_helpdesk_ticket_with_custom_fields
        approver = Account.current.users.find_by(id: current_approval.member_id)
        send_notification = obj.new(params: { object_id: current_approval.id, options: { approver_id: approver.id } })
        expect(send_notification.send(:payload)).to eq(expected_payload(params: { response_type: :response_helpdesk_ticket_custom_fields_with_user_name, approval: current_approval }))
        send_notification.call
      end
    end
  end

  context 'when context enhancements flag phase 2 flag is enabled' do

    context 'when ticket type is Helpdesk::Ticket and no catalog item is added' do
      it 'sends approval card with all default fields' do
        allow_any_instance_of(Account).to receive(:slack_context_enhancement_in_ticket_view?).and_return(true)
        allow_any_instance_of(Account).to receive(:context_enhancement_in_ticket_view_phase2?).and_return(true)
        @agent.make_current
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        allow_any_instance_of(Itil::Approval).to receive(:public_url).and_return("https://localhost.freshgenie.com/public/approvals/token?value=dummy")
        approval = create_approval_for_incident_ticket
        approver = Account.current.users.find_by(id: approval.member_id)
        send_notification = obj.new(params: { object_id: approval.id, options: { approver_id: approver.id } })
        expect(send_notification.send(:payload)).to eq(expected_payload(params: { response_type: :incident_approval_response, approval: approval}))
        send_notification.call
      end
    end
  end

  describe 'Approvals microservice cases' do

    def rpc_name
      :FilterSingleApproval
    end

    def client_type
      Approvals::V1::Private::Client
    end

    def service_name
      :Private
    end

    before_all do
      @agent.make_current
      Thread.current[:http_user_agent] = 'test user agent'
      @ticket = create_ticket(ticket_type: 'Service Request')
    end

    before(:each) do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      allow_any_instance_of(Approval::Record::Base).to receive(:generate_jwt_token).and_return('test_token')
      allow_any_instance_of(ServiceBot::Actions::ButtonsHelper).to receive(:show_approval_approval_status?).and_return(true)
    end

    it 'sends approval card with @user_handle with user handle is present' do
      allow_any_instance_of(ServiceBot::Slack::UserInfo).to receive(:call).and_return({ user_handle: "@test_user" })
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      allow_any_instance_of(Account).to receive(:slack_context_enhancement_in_ticket_view?).and_return(false)
      base_resp = scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, user_id: @agent.id, member_id: @agent.id })
      mocked_response_hash = scoped_single_approval_response(response: base_resp)
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      current_approval = ::Approval::Record::Base.call(response: base_resp)
      approver = Account.current.users.find_by(id: current_approval.member_id)
      send_notification = obj.new(params: { object_id: current_approval.id, options: { approver_id: approver.id } })
      expect(send_notification.send(:payload)).to eq(expected_payload(params: { response_type: :response_helpdesk_ticket, approval: current_approval }))
      send_notification.call
    end

    it 'sends approval card with @user_handle with user handle is not present' do
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      allow_any_instance_of(Account).to receive(:slack_context_enhancement_in_ticket_view?).and_return(false)
      base_resp = scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, user_id: @agent.id, member_id: @agent.id })
      mocked_response_hash = scoped_single_approval_response(response: base_resp)
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      current_approval = ::Approval::Record::Base.call(response: base_resp)
      approver = Account.current.users.find_by(id: current_approval.member_id)
      send_notification = obj.new(params: { object_id: current_approval.id, options: { approver_id: approver.id } })
      expect(send_notification.send(:payload)).to eq(expected_payload(params: { response_type: :response_helpdesk_ticket_with_user_name, approval: current_approval }))
      send_notification.call
    end

    it 'sends approval card without approve and reject button if approval is not in requested state' do
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      allow_any_instance_of(Account).to receive(:slack_context_enhancement_in_ticket_view?).and_return(false)
      base_resp = scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, user_id: @agent.id, member_id: add_new_user(@account).id, approval_status: 2 })
      mocked_response_hash = scoped_single_approval_response(response: base_resp)
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      current_approval = ::Approval::Record::Base.call(response: base_resp)
      approver = Account.current.users.find_by(id: current_approval.member_id)
      send_notification = obj.new(params: { object_id: current_approval.id, options: { approver_id: approver.id } })
      expect(send_notification.send(:payload)).to eq(expected_payload(params: { response_type: :response_helpdesk_ticket_completed_approval, approval: current_approval }))
      send_notification.call
    end

    it 'when approval is not available - negative case' do
      mocked_response_hash = scoped_single_approval_response(response: {})
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      expect(obj.new(params: { object_id: 123, options: { approver_id: @agent.id } }).send(:approval_from_service)).to be_nil
    end
  end
end

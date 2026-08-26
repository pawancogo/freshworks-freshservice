# frozen_string_literal: true
require 'spec_helper'
require_relative './approval_filter_response_helper.rb'
require_relative './approval_filter_request_payload_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Slack::HomeTab::ApprovalFilter do
  include ApprovalFilterResponseHelper
  include TicketHelper
  include Itil::ApprovalHelper
  include Itil::ChangeHelper
  include ApprovalFilterRequestPayloadHelper
  include Catalog::ItemHelper
  include AttachmentHelper
  include RolesHelper
  include ::Itil::ApprovalsMicroserviceHelper

  before { @agent.make_current }
  before_all do
    @account.main_portal_from_cache.make_current
    @requester = add_new_user(@account, { active: true })
    manage_user_role = create_role(name: Faker::Name.name, privilege_list: %w(work_on_projects view_manage_project_task_reports manage_own_projects admin_tasks manage_tickets reply_ticket view_admin create_changes edit_changes))
    @agent = add_test_agent(@account, role: manage_user_role.id).make_current
  end

  describe '#call' do

    before(:each) do
      workspace_resource = double('WorkspaceResource', configs: {'inputs' => {'version' => 4}})
      allow(ServiceBot::Slack::WorkspaceResource).to receive(:new).and_return(workspace_resource)
    end

    context 'when approvals are in requested status' do
      it 'returns all approvals' do
        @agent.make_current
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        ticket = create_ticket(ticket_type: 'Service Request')
        stub_approval_public_url
        approval = create_service_request_approval(approvable: ticket, member_id: @agent.id)
        expect(ServiceBot::ExperienceHandler::Slack::HomeTab::ApprovalFilter.new(params: payload).call).to eq(response_view({ response_type: :approval_filter_found_view, ticket: ticket, approval: approval, profile_unique_id: profile_unique_id }))
      end

      it 'returns no pending approvals view when approval is different' do
        @agent.make_current
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        ticket = create_ticket(ticket_type: 'Service Request')
        stub_approval_public_url
        approval = create_service_request_approval(approvable: ticket, member_id: @agent.id)
        allow(ServiceBot::Actions::ButtonAccessHelper).to receive(:show_approval_form?).and_return(false)
        expect(ServiceBot::ExperienceHandler::Slack::HomeTab::ApprovalFilter.new(params: payload).call).to eq(response_view({ response_type: :approval_filter_found_view, ticket: ticket, approval: approval, profile_unique_id: profile_unique_id }))
      end
    end

    context 'when approvals are in peer responded status' do
      it 'returns no pending approvals found response' do
        @agent.make_current
        allow_any_instance_of(User).to receive(:privilege?).with(any_args).and_return(true)
        stub_approval_public_url
        ticket = create_ticket(ticket_type: 'Service Request')
        approval = create_service_request_approval(approvable: ticket, member_id: @agent.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded])
        expect(ServiceBot::ExperienceHandler::Slack::HomeTab::ApprovalFilter.new(params: payload).call).to eq(response_view({ response_type: :no_pending_approvals_view, ticket: ticket, approval: approval, profile_unique_id: profile_unique_id }))
      end
    end

    context 'when approvals are in approved status' do
      it 'returns no pending approvals view' do
        @agent.make_current
        allow_any_instance_of(User).to receive(:privilege?).with(any_args).and_return(true)
        ticket = create_ticket(ticket_type: 'Service Request')
        approval = create_service_request_approval(approvable: ticket, member_id: @agent.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
        expect(ServiceBot::ExperienceHandler::Slack::HomeTab::ApprovalFilter.new(params: payload).call).to eq(response_view({ response_type: :no_pending_approvals_view, ticket: ticket, approval: approval, profile_unique_id: profile_unique_id }))
      end
    end

    context 'when approvable type is itil::change' do
      it 'returns all approvals' do
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        requester = add_new_user(@account)
        stub_approval_public_url
        change = create_change({ requester_id: requester.id, planned_start_date: '2022-11-17 11:30:00', planned_end_date: '2022-11-27 12:30:00' })
        approval = create_approval(approvable: change,
                                   member_id: requester.id, delegatee_id: @agent.id)
        @agent.make_current
        expect(ServiceBot::ExperienceHandler::Slack::HomeTab::ApprovalFilter.new(params: payload).call).to eq(response_view({ response_type: :approval_change_filter_found_view, ticket: change, approval: approval, profile_unique_id: profile_unique_id }))
      end
    end

    context 'when approvable type is itil::change and planned dates not found' do
      it 'returns all approvals' do
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        requester = add_new_user(@account)
        stub_approval_public_url
        change = create_change({ requester_id: requester.id, planned_start_date: nil, planned_end_date: nil })
        approval = create_approval(approvable: change,
                                   member_id: requester.id, delegatee_id: @agent.id)
        @agent.make_current
        expect(ServiceBot::ExperienceHandler::Slack::HomeTab::ApprovalFilter.new(params: payload).call).to eq(response_view({ response_type: :approval_change_filter_with_out_dates_found_view, ticket: change, approval: approval, profile_unique_id: profile_unique_id }))
      end
    end

    context 'when pending approvals are not available' do
      it 'returns no pending approvals view' do
        @agent.make_current
        allow_any_instance_of(User).to receive(:privilege?).with(any_args).and_return(true)
        ticket = create_ticket(ticket_type: 'Service Request')
        expect(ServiceBot::ExperienceHandler::Slack::HomeTab::ApprovalFilter.new(params: payload).call).to eq(response_view({ response_type: :no_pending_approvals_view, ticket: ticket, profile_unique_id: profile_unique_id }))
      end
    end

    context 'when approvals available to show in next page' do
      it 'returns approvals with show_next_button set to true' do
        @agent.make_current
        create_approval_requests(count: 10)
        approval_filter = ServiceBot::ExperienceHandler::Slack::HomeTab::ApprovalFilter.new(params: payload(params: { page: 1}))
        template_params = approval_filter.send(:template_params)
        expect(template_params.dig(:meta, :show_next_button)).to be true
        expect(template_params.dig(:meta, :show_previous_button)).to be false
        expect(template_params.dig(:meta, :next_page)).to eq(2)
        expect(template_params.dig(:meta, :prev_page)).to be nil
      end
    end

    context 'when approvals available to show in prev page' do
      it 'returns approvals with show_prev_button set to true' do
        @agent.make_current
        create_approval_requests(count: 10)
        approval_filter = ServiceBot::ExperienceHandler::Slack::HomeTab::ApprovalFilter.new(params: payload(params: { page: 2 }))
        template_params = approval_filter.send(:template_params)
        expect(template_params.dig(:meta, :show_next_button)).to be false
        expect(template_params.dig(:meta, :show_previous_button)).to be true
        expect(template_params.dig(:meta, :next_page)).to be nil
        expect(template_params.dig(:meta, :prev_page)).to eq(1)
      end
    end

    context 'when approvals available to show in prev page' do
      it 'returns approvals with show_prev_button set to true' do
        @agent.make_current
        create_approval_requests(count: 10)
        approval_filter = ServiceBot::ExperienceHandler::Slack::HomeTab::ApprovalFilter.new(params: payload(params: { page: 2 }))
        template_params = approval_filter.send(:template_params)
        expect(template_params.dig(:meta, :show_next_button)).to be false
        expect(template_params.dig(:meta, :show_previous_button)).to be true
        expect(template_params.dig(:meta, :next_page)).to be nil
        expect(template_params.dig(:meta, :prev_page)).to eq(1)
      end
    end

    def create_approval_requests(count: 1)
      count.times do
        ticket = create_ticket(ticket_type: 'Service Request')
        create_service_request_approval(approvable: ticket, member_id: @agent.id)
      end
    end

    context 'when slack_upgrade is true and user has privilege to admin_tasks' do
      it 'returns show upgrade banner template' do
        workspace_resource = double('WorkspaceResource', configs: {'inputs' => {'version' => '3'}})
        allow(ServiceBot::Slack::WorkspaceResource).to receive(:new).and_return(workspace_resource)
        allow(Account.current).to receive(:mee_slack_reactions_write?).and_return(true)
        allow_any_instance_of(Account).to receive(:slack_document?).and_return(true)
        @agent.make_current
        allow_any_instance_of(User).to receive(:privilege?).with(any_args).and_return(true)
        ticket_filter = ServiceBot::ExperienceHandler::Slack::HomeTab::ApprovalFilter.new(params: payload).call
        expect(ticket_filter).to eq(response_view({ response_type: :show_upgrade_banner_template, client_version:"4", message: I18n.t('answer_bot.slack.welcome_message',  user_name: @agent.first_name), profile_unique_id: profile_unique_id}))
      end
    end

    context 'when approvals are in requested status and context enhancement flag is enabled' do
      it 'returns all approvals' do
        @agent.make_current
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        stub_approval_public_url
        stub_context_enhancement_feature
        ticket = create_ticket({ ticket_type: 'Service Request' })
        approval = create_approval_with_custom_fields(ticket)
        expect(ServiceBot::ExperienceHandler::Slack::HomeTab::ApprovalFilter.new(params: payload).call).to eq(response_view({ response_type: :approval_filter_with_all_buttons_context_enhancement, ticket: ticket, approval: approval, profile_unique_id: profile_unique_id }))
      end

      it 'returns no pending approvals view when approval is different' do
        @agent.make_current
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        stub_approval_public_url
        stub_context_enhancement_feature
        ticket = create_ticket({ ticket_type: 'Service Request' })
        approval = create_helpdesk_ticket_approval_with_attachments(ticket)
        allow(ServiceBot::Actions::ButtonAccessHelper).to receive(:show_approval_form?).and_return(false)
        expect(ServiceBot::ExperienceHandler::Slack::HomeTab::ApprovalFilter.new(params: payload).call).to eq(response_view({ response_type: :approval_filter_with_all_buttons_context_enhancement, ticket: ticket, approval: approval, profile_unique_id: profile_unique_id }))
      end

      it 'when approval does not contain requested item, requested item button is not added in home page' do
        @agent.make_current
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        allow_any_instance_of(ServiceBot::Actions::ButtonAccessHelper).to receive(:show_requested_items?).and_return(false)
        stub_approval_public_url
        stub_context_enhancement_feature
        ticket = create_ticket(ticket_type: 'Service Request')
        stub_approval_public_url
        approval = create_approval_with_custom_fields(ticket)
        expect(ServiceBot::ExperienceHandler::Slack::HomeTab::ApprovalFilter.new(params: payload).call).to eq(response_view({ response_type: :approval_filter_found_view_context_enhancement, ticket: ticket, approval: approval, profile_unique_id: profile_unique_id }))
      end
    end

    context 'when approvals are in peer responded status and context enhancement flag is enabled' do
      it 'returns all approvals' do
        @agent.make_current
        allow_any_instance_of(User).to receive(:privilege?).with(any_args).and_return(true)
        stub_approval_public_url
        stub_context_enhancement_feature
        ticket = create_ticket({ ticket_type: 'Service Request' })
        approval = create_approval_with_custom_fields(ticket)
        expect(ServiceBot::ExperienceHandler::Slack::HomeTab::ApprovalFilter.new(params: payload).call).to eq(response_view({ response_type: :approval_filter_with_all_buttons_context_enhancement, ticket: ticket, approval: approval, profile_unique_id: profile_unique_id }))
      end
    end

    context 'when approvals are in approved status and context enhancement flag is enabled' do
      it 'returns no pending approvals view' do
        @agent.make_current
        allow_any_instance_of(User).to receive(:privilege?).with(any_args).and_return(true)
        ticket = create_ticket({ ticket_type: 'Service Request' })
        expect(ServiceBot::ExperienceHandler::Slack::HomeTab::ApprovalFilter.new(params: payload).call).to eq(response_view({ response_type: :no_pending_approvals_view, ticket: ticket, profile_unique_id: profile_unique_id }))
      end
    end
  end

  describe '#Approvals microservice cases' do

    def client_type
      Approvals::V1::Private::Client
    end

    def service_name
      :Private
    end

    def rpc_name
      :FilterMultipleApproval
    end

    before_all do
      @agent.make_current
      Thread.current[:http_user_agent] = 'test user agent'
      @ticket = create_ticket(ticket_type: 'Service Request')
    end

    before(:each) do
      allow_any_instance_of(User).to receive(:privilege?).with(any_args).and_return(true)
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
    end

    it 'should return requested status approvals' do
      workspace_resource = double('WorkspaceResource', configs: {'inputs' => {'version' => 4}})
      allow(ServiceBot::Slack::WorkspaceResource).to receive(:new).and_return(workspace_resource)
      allow_any_instance_of(ServiceBot::Actions::ButtonsHelper).to receive(:show_approval_approval_status?).and_return(true)
      approvals_list = [ scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]}) ]
      mocked_response_hash = scoped_approvals_microservice_list_response(list_response: approvals_list)
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      approval = ::Approval::Record::Base.call(response: approvals_list.first)
      expect(ServiceBot::ExperienceHandler::Slack::HomeTab::ApprovalFilter.new(params: payload).call).to eq(response_view({ response_type: :approval_filter_found_view, ticket: @ticket, approval: approval, profile_unique_id: profile_unique_id}))
    end

    it 'should return no pending approvals view when user have no pending approvals' do
      workspace_resource = double('WorkspaceResource', configs: {'inputs' => {'version' => 4}})
      allow(ServiceBot::Slack::WorkspaceResource).to receive(:new).and_return(workspace_resource)
      mocked_response_hash = scoped_approvals_microservice_list_response(list_response: {})
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      expect(ServiceBot::ExperienceHandler::Slack::HomeTab::ApprovalFilter.new(params: payload).call).to eq(response_view({ response_type: :no_pending_approvals_view, profile_unique_id: profile_unique_id }))
    end

    it 'returns approvals with show_next_button set to true when approvals available to show in next page' do
      workspace_resource = double('WorkspaceResource', configs: {'inputs' => {'version' => 4}})
      allow(ServiceBot::Slack::WorkspaceResource).to receive(:new).and_return(workspace_resource)
      approvals_list = []
      10.times do
        approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]})
      end
      mocked_response_hash = scoped_approvals_microservice_list_response(list_response: approvals_list)
      approval_filter = ServiceBot::ExperienceHandler::Slack::HomeTab::ApprovalFilter.new(params: payload(params: { page: 1}))
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      template_params = approval_filter.send(:template_params)
      expect(template_params.dig(:meta, :show_next_button)).to be nil
      expect(template_params.dig(:meta, :show_previous_button)).to be nil
      expect(template_params.dig(:meta, :next_page)).to be nil
      expect(template_params.dig(:meta, :prev_page)).to be nil
    end
  end

  def stub_approval_public_url
    allow_any_instance_of(Itil::Approval).to receive(:public_url).and_return('https://localhost.freshgenie.com/public/approvals/token?value=dummyCJhbGciOiJIUzI1NiJ9')
  end

  def stub_context_enhancement_feature
    allow_any_instance_of(Account).to receive(:context_enhancement_in_ticket_view_phase2?).and_return(true)
  end

  def profile_unique_id
    payload.dig(:app_users).first.dig(:profile, :profile_unique_id)
  end
end

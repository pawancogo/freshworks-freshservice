# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::NotificationsWorker do
  include TicketHelper
  include NoteHelper
  include Itil::ApprovalHelper
  include Itil::ChangeHelper
  include RolesHelper
  include ::Itil::ApprovalsMicroserviceHelper

  before_all do
    @requester = add_new_user(@account, { active: true })
    manage_user_role = create_role(name: Faker::Name.name, privilege_list: %w(manage_tickets reply_ticket view_admin create_changes edit_changes))
    @agent = add_test_agent(@account, role: manage_user_role.id)
    @account.main_portal_from_cache.make_current
  end

  before do
    allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(false)
  end

  let(:worker) { described_class.new }

  let(:non_existing_ticket_id) do
    @account.tickets.last.id + Faker::Number.number(digits: 10).to_i
  end

  describe '#perform' do
    context 'when response is not nil' do
      it 'should push to channel' do
        allow_any_instance_of(ServiceBot::NotificationsWorker).to receive(:channel_id).and_return(1034)
        ticket = create_ticket({ status: 2, requester_id: @requester.id })
        expect(worker).to receive(:push_response_to_channels).once
        worker.perform({ notification_type: 'ticket_status_change', object_id: ticket.id })
      end
    end

    context 'when response is nil' do
      it 'should not push to channel' do
        allow_any_instance_of(ServiceBot::NotificationsWorker).to receive(:channel_id).and_return(1034)
        expect(worker).to receive(:push_response_to_channels).never
        worker.perform({ notification_type: 'ticket_status_change', object_id: non_existing_ticket_id })
      end
    end

    context 'when account is on v2 version' do
      it 'should not push to channel' do
        ticket = create_ticket({ status: 2, requester_id: @requester.id })
        worker.instance_variable_set(:@v2_account, true)
        expect(worker).to receive(:push_response_to_channels).never
        worker.perform({ notification_type: 'ticket_status_change', object_id: ticket.id })
      end
    end

    context 'when circuit fails during API request' do
      it 'should fail notification worker' do
        allow_any_instance_of(ServiceBot::NotificationsWorker).to receive(:channel_id).and_return(1034)
        allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_raise(Circuitbox::OpenCircuitError.new(:test_handler))
        ticket = create_ticket({ status: 2, requester_id: @requester.id })
        worker.perform({ notification_type: 'ticket_status_change', object_id: ticket.id })
      end
    end
  end

  describe '#ticket_status_change' do
    context 'when ticket available for user' do
      context  'when user is requester' do
        it 'should construct messages as Being Processed' do
          allow_any_instance_of(Account).to receive(:installed_app_data).and_return(msteams_installed_app)
          ticket = create_ticket({ status: 2, requester_id: @requester.id })
          response = JSON.parse(worker.send(:ticket_status_change, ticket.id))
          values = response.dig('override', 'MS_TEAMS', 'values')
          expect(values['ticket']['display_id']).to eq(ticket.display_id)
          expect(values['message']).to eq('Being Processed')
        end
      end

      context 'when user is agent' do
        it 'should construct messages as Your ticket has been marked as **Open**' do
          allow_any_instance_of(Account).to receive(:installed_app_data).and_return(msteams_installed_app)
          ticket = create_ticket({ status: 2, requester_id: @agent.id })
          response = JSON.parse(worker.send(:ticket_status_change, ticket.id))
          values = response.dig('override', 'MS_TEAMS', 'values')
          expect(values['ticket']['display_id']).to eq(ticket.display_id)
          expect(values['message']).to eq('Your ticket has been marked as **Open** ')
        end
      end

      it 'sends ticket status change notification for v2 account' do
        ticket = create_ticket({ status: 2, requester_id: @requester.id })
        worker.instance_variable_set(:@v2_account, true)
        expect(worker).to receive(:push_response_to_channels).never
        expect_any_instance_of(ServiceBot::Msteams::Notifications::TicketStatusChangeNotification).to receive(:call).once
        response = worker.send(:ticket_status_change, ticket.id)
        expect(response).to be_nil
      end
    end

    context 'when ticket not available for user' do
      it 'should response be nil' do
        allow_any_instance_of(Account).to receive(:installed_app_data).and_return(msteams_installed_app)
        response = worker.send(:ticket_status_change, non_existing_ticket_id)
        expect(response).to be(nil)
      end
    end
  end

  describe '#ticket_agent_update' do
    context 'when ticket available for user' do
      it 'should construct proper response' do
        allow_any_instance_of(ServiceBot::NotificationsWorker).to receive(:channel_id).and_return(1034)
        ticket = create_ticket({ status: 3, requester_id: @requester.id, responder_id: @agent.id })
        response = JSON.parse(worker.send(:ticket_agent_update, ticket.id))
        values = response.dig('override', 'MS_TEAMS', 'values')
        expect(values['ticket']['display_id']).to eq(ticket.display_id)
        expect(values['message']).to eq(I18n.t('answer_bot.ticket_agent_update',  user_name: @agent.first_name(strip: true) ))
      end

      it 'sends ticket update notification for v2 account' do
        ticket = create_ticket({ status: 3, requester_id: @requester.id, responder_id: @agent.id })
        worker.instance_variable_set(:@v2_account, true)
        expect(worker).to receive(:push_response_to_channels).never
        expect_any_instance_of(ServiceBot::Msteams::Notifications::TicketUpdateNotification).to receive(:call).once
        response = worker.send(:ticket_agent_update, ticket.id)
        expect(response).to be_nil
      end
    end

    context 'when ticket not available for user' do
      it 'should response be nil' do
        allow_any_instance_of(ServiceBot::NotificationsWorker).to receive(:channel_id).and_return(1034)
        response = worker.send(:ticket_agent_update, non_existing_ticket_id)
        expect(response).to be(nil)
      end
    end
  end

  describe '#ticket_property_update' do
    context 'when ticket available for user and both status and priority changed' do
      it 'should construct proper response' do
        allow_any_instance_of(ServiceBot::NotificationsWorker).to receive(:channel_id).and_return(1034)
        ticket = create_ticket({ status: 1, requester_id: @requester.id, responder_id: @agent.id })
        response = JSON.parse(worker.send(:ticket_property_update, ticket.id, { properties: { status: [2, 3], priority: [2, 3] }, event_performer: @agent.name }))
        values = response.dig('override', 'MS_TEAMS', 'values')
        status_hash = Helpdesk::TicketStatus.status_names_from_cache(Account.current).to_h
        expect(values['ticket']['display_id']).to eq(ticket.display_id)
        expect(values['ticket']['status']).to eq(I18n.t('answer_bot.ticket_property_transition',  previous_state: status_hash[2], current_state: status_hash[3] ))
        expect(values['ticket']['priority']).to eq(I18n.t('answer_bot.ticket_property_transition',  previous_state: TicketConstants.translate_priority_name(2), current_state: TicketConstants.translate_priority_name(3) ))
        expect(values['message']).to eq(I18n.t('answer_bot.ticket_property_update',  event_performer: @agent.name, properties: "#{I18n.t('answer_bot.templates.status')} and #{I18n.t('answer_bot.templates.priority')}" ))
      end

      it 'sends ticket update notification for v2 account' do
        worker.instance_variable_set(:@v2_account, true)
        expect(worker).to receive(:push_response_to_channels).never
        expect_any_instance_of(ServiceBot::Msteams::Notifications::TicketUpdateNotification).to receive(:call).once
        ticket = create_ticket({ status: 1, requester_id: @requester.id, responder_id: @agent.id })
        response = worker.send(:ticket_property_update, ticket.id, { properties: { status: [2, 3], priority: [2, 3] }, event_performer: @agent.name })
        expect(response).to be_nil
      end
    end

    context 'when ticket available for user and only status changed' do
      it 'should construct proper response' do
        allow_any_instance_of(ServiceBot::NotificationsWorker).to receive(:channel_id).and_return(1034)
        ticket = create_ticket({ status: 1, requester_id: @requester.id, responder_id: @agent.id })
        response = JSON.parse(worker.send(:ticket_property_update, ticket.id, { properties: { status: [3, 4] }, event_performer: @agent.name }))
        values = response.dig('override', 'MS_TEAMS', 'values')
        status_hash = Helpdesk::TicketStatus.status_names_from_cache(Account.current).to_h
        expect(values['ticket']['display_id']).to eq(ticket.display_id)
        expect(values['ticket']['status']).to eq(I18n.t('answer_bot.ticket_property_transition',  previous_state: status_hash[3], current_state: status_hash[4] ))
        expect(values['message']).to eq(I18n.t('answer_bot.ticket_property_update',  event_performer: @agent.name, properties: I18n.t('answer_bot.templates.status') ))
      end
    end

    context 'when ticket not available for user' do
      it 'should response be nil' do
        allow_any_instance_of(ServiceBot::NotificationsWorker).to receive(:channel_id).and_return(1034)
        response = worker.send(:ticket_property_update, non_existing_ticket_id)
        expect(response).to be(nil)
      end
    end
  end

  describe '#ticket_note_requester' do
    context 'when note ticket available for user' do
      it 'should construct proper response' do
        allow_any_instance_of(ServiceBot::NotificationsWorker).to receive(:channel_id).and_return(1034)
        ticket = create_ticket({ status: 1, requester_id: @requester.id })
        ticket_note = create_note({ source: ticket.source, ticket_id: ticket.id, user_id: @requester.id })
        response = JSON.parse(worker.send(:ticket_note_requester, ticket_note.id))
        values = response.dig('override', 'MS_TEAMS', 'values')
        expect(values['note']['display_id']).to eq(ticket.display_id)
        expect(values['meta']['show_private_note']).to be_falsey
        expect(values['meta']['show_reply']).to be_truthy
        expect(values['message']).to eq(I18n.t('answer_bot.ticket_note_requester',  user_name: @requester.first_name(strip: true) ))
      end

      it 'sends ticket note notification for v2 account' do
        worker.instance_variable_set(:@v2_account, true)
        expect(worker).to receive(:push_response_to_channels).never
        expect_any_instance_of(ServiceBot::Msteams::Notifications::TicketNoteNotification).to receive(:call).once
        ticket = create_ticket({ status: 1, requester_id: @requester.id })
        ticket_note = create_note({ source: ticket.source, ticket_id: ticket.id, user_id: @requester.id })
        response = worker.send(:ticket_note_requester, ticket_note.id)
        expect(response).to be_nil
      end
    end

    context 'when note ticket not available for user' do
      it 'should response be nil' do
        allow_any_instance_of(ServiceBot::NotificationsWorker).to receive(:channel_id).and_return(1034)
        response = worker.send(:ticket_note_requester, non_existing_ticket_id)
        expect(response).to be(nil)
      end
    end
  end

  describe '#ticket_note_agent' do
    context 'when note ticket available for user' do
      it 'should construct proper response which coming from email source' do
        allow_any_instance_of(ServiceBot::NotificationsWorker).to receive(:channel_id).and_return(1034)
        ticket = create_ticket({ status: 1, requester_id: @agent.id })
        ticket_note = create_note({ source: 0, ticket_id: ticket.id, user_id: @agent.id })
        response = JSON.parse(worker.send(:ticket_note_agent, ticket_note.id, { user_id: @requester.id }))
        values = response.dig('override', 'MS_TEAMS', 'values')
        expect(values['note']['display_id']).to eq(ticket.display_id)
        expect(values['meta']['show_private_note']).to be_truthy
        expect(values['meta']['show_reply']).to be_falsey
        expect(values['message']).to eq(I18n.t('answer_bot.ticket_note_reply',  user_name: @agent.first_name(strip: true) ))
      end

      it 'sends ticket note notification for v2 account' do
        worker.instance_variable_set(:@v2_account, true)
        expect(worker).to receive(:push_response_to_channels).never
        expect_any_instance_of(ServiceBot::Msteams::Notifications::TicketNoteNotification).to receive(:call).once
        ticket = create_ticket({ status: 1, requester_id: @agent.id })
        ticket_note = create_note({ source: 0, ticket_id: ticket.id, user_id: @agent.id })
        response = worker.send(:ticket_note_agent, ticket_note.id, { user_id: @requester.id })
        expect(response).to be_nil
      end

      it 'should construct proper response which coming from note source and note is private' do
        allow_any_instance_of(ServiceBot::NotificationsWorker).to receive(:channel_id).and_return(1034)
        ticket = create_ticket({ status: 1, requester_id: @agent.id })
        ticket_note = create_note({ source: 2, ticket_id: ticket.id, user_id: @agent.id, private: true })
        response = JSON.parse(worker.send(:ticket_note_agent, ticket_note.id, { user_id: @requester.id }))
        values = response.dig('override', 'MS_TEAMS', 'values')
        expect(values['note']['display_id']).to eq(ticket.display_id)
        expect(values['meta']['show_private_note']).to be_truthy
        expect(values['meta']['show_reply']).to be_falsey
        expect(values['message']).to eq(I18n.t('answer_bot.ticket_note_private',  user_name: @agent.first_name(strip: true) ))
      end

      it 'should construct proper response which coming from note source and note is public' do
        allow_any_instance_of(ServiceBot::NotificationsWorker).to receive(:channel_id).and_return(1034)
        ticket = create_ticket({ status: 1, requester_id: @agent.id })
        ticket_note = create_note({ source: 2, ticket_id: ticket.id, user_id: @agent.id })
        ticket_note.incoming = false
        ticket_note.save!
        response = JSON.parse(worker.send(:ticket_note_agent, ticket_note.id, { user_id: @requester.id }))
        values = response.dig('override', 'MS_TEAMS', 'values')
        expect(values['note']['display_id']).to eq(ticket.display_id)
        expect(values['meta']['show_private_note']).to be_truthy
        expect(values['meta']['show_reply']).to be_falsey
        expect(values['message']).to eq(I18n.t('answer_bot.ticket_note_public',  user_name: @agent.first_name(strip: true) ))
      end

      it 'should construct proper response which coming from contextual_collab_note source and note is private' do
        allow_any_instance_of(ServiceBot::NotificationsWorker).to receive(:channel_id).and_return(1034)
        ticket = create_ticket({ status: 1, requester_id: @agent.id })
        ticket_note = create_note({ source: 8, ticket_id: ticket.id, user_id: @agent.id, private: true })
        response = JSON.parse(worker.send(:ticket_note_agent, ticket_note.id, { user_id: @requester.id }))
        values = response.dig('override', 'MS_TEAMS', 'values')
        expect(values['note']['display_id']).to eq(ticket.display_id)
        expect(values['meta']['show_private_note']).to be_truthy
        expect(values['meta']['show_reply']).to be_falsey
        expect(values['message']).to eq(I18n.t('answer_bot.ticket_note_private',  user_name: @agent.first_name(strip: true) ))
      end

      it 'should construct proper response which coming from contextual_collab_note source and note is public' do
        allow_any_instance_of(ServiceBot::NotificationsWorker).to receive(:channel_id).and_return(1034)
        ticket = create_ticket({ status: 1, requester_id: @agent.id })
        ticket_note = create_note({ source: 8, ticket_id: ticket.id, user_id: @agent.id })
        ticket_note.incoming = false
        ticket_note.save!
        response = JSON.parse(worker.send(:ticket_note_agent, ticket_note.id, { user_id: @requester.id }))
        values = response.dig('override', 'MS_TEAMS', 'values')
        expect(values['note']['display_id']).to eq(ticket.display_id)
        expect(values['meta']['show_private_note']).to be_truthy
        expect(values['meta']['show_reply']).to be_falsey
        expect(values['message']).to eq(I18n.t('answer_bot.ticket_note_public',  user_name: @agent.first_name(strip: true) ))
      end
    end

    context 'when note ticket not available for user' do
      it 'should response be nil' do
        response = worker.send(:ticket_note_agent, non_existing_ticket_id)
        expect(response).to be(nil)
      end
    end
  end

  describe '#collaborator_approval' do
    context 'when approval available for user' do
      it 'should construct proper response' do
        allow_any_instance_of(User).to receive(:has_change_permission?).and_return(true)
        allow_any_instance_of(ServiceBot::NotificationsWorker).to receive(:channel_id).and_return(1034)
        approval = create_approval({ member_id: @requester.id, delegatee_id: @agent.id })
        response = JSON.parse(worker.send(:collaborator_approval, approval.id, { approver_id: @agent.id }))
        values = response.dig('override', 'MS_TEAMS', 'values')
        expect(values['approval']['approval_id']).to eq(approval.id)
        expect(values['meta']['reply_note']).to be_truthy
        expect(values['meta']['private_note']).to be_truthy
        expect(values['message']).to eq(I18n.t('answer_bot.collaborator_approval',  approval_requester_name: approval.user.first_name(strip: true) ))
      end

      it 'sends approval notification for v2 account' do
        worker.instance_variable_set(:@v2_account, true)
        expect(worker).to receive(:push_response_to_channels).never
        expect_any_instance_of(ServiceBot::Msteams::Notifications::ApprovalNotification).to receive(:call).once
        approval = create_approval({ member_id: @requester.id, delegatee_id: @agent.id })
        response = worker.send(:collaborator_approval, approval.id, { approver_id: @agent.id })
        expect(response).to be_nil
      end

      it 'adds virtual agent logger data for msteams change approval event' do
        allow_any_instance_of(ServiceBot::NotificationsWorker).to receive(:channel_id).and_return(1034)
        expect(worker).to receive(:track_approval_metrics).with(:change_approval).once
        change = create_change({ requester_id: @requester.id, planned_start_date: nil, planned_end_date: nil })
        approval = create_approval(approvable: change, member_id: @requester.id, delegatee_id: @agent.id)
        worker.send(:collaborator_approval, approval.id, { approver_id: @agent.id })
      end

      it 'adds virtual agent logger data for msteams sr approval event' do
        allow_any_instance_of(ServiceBot::NotificationsWorker).to receive(:channel_id).and_return(1034)
        expect(worker).to receive(:track_approval_metrics).with(:sr_approval).once
        approval = create_service_request_approval(approvable: @ticket, member_id: @agent.id)
        worker.send(:collaborator_approval, approval.id, { approver_id: @agent.id })
      end
    end

    context 'when approval not available for user' do
      it 'should response be nil' do
        allow_any_instance_of(ServiceBot::NotificationsWorker).to receive(:channel_id).and_return(1034)
        response = worker.send(:collaborator_approval, non_existing_ticket_id)
        expect(response).to be(nil)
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
    end

    context 'when approval available for user' do
      it 'should construct proper response' do
        allow_any_instance_of(User).to receive(:has_change_permission?).and_return(true)
        allow_any_instance_of(ServiceBot::NotificationsWorker).to receive(:channel_id).and_return(1034)
        approval = scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, user_id: @agent.id, member_id: @requester.id })
        mocked_response_hash = scoped_single_approval_response(response: approval)
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        response = JSON.parse(worker.send(:collaborator_approval, approval[:id], { approver_id: @agent.id }))
        values = response.dig('override', 'MS_TEAMS', 'values')
        expect(values['approval']['approval_id']).to eq(approval[:id])
        expect(values['meta']['reply_note']).to be_truthy
        expect(values['meta']['private_note']).to be_truthy
        expect(values['message']).to eq(I18n.t('answer_bot.collaborator_approval',  approval_requester_name: @agent.first_name(strip: true) ))
      end

      it 'sends approval notification for v2 account' do
        worker.instance_variable_set(:@v2_account, true)
        expect(worker).to receive(:push_response_to_channels).never
        expect_any_instance_of(ServiceBot::Msteams::Notifications::ApprovalNotification).to receive(:call).once
        approval = scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, user_id: @agent.id, member_id: @requester.id })
        mocked_response_hash = scoped_single_approval_response(response: approval)
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        response = worker.send(:collaborator_approval, approval[:id], { approver_id: @agent.id })
        expect(response).to be_nil
      end

      it 'adds virtual agent logger data for msteams change approval event' do
        allow_any_instance_of(ServiceBot::NotificationsWorker).to receive(:channel_id).and_return(1034)
        expect(worker).to receive(:track_approval_metrics).with(:change_approval).once
        change = create_change({ requester_id: @requester.id, planned_start_date: nil, planned_end_date: nil })
        approval = scoped_approvals_microservice_base_response(options: { approvable_id: change.id, approvable_type: 'Itil::Change', user_id: @agent.id, member_id: @requester.id })
        mocked_response_hash = scoped_single_approval_response(response: approval)
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        worker.send(:collaborator_approval, approval[:id], { approver_id: @agent.id })
      end

      it 'adds virtual agent logger data for msteams sr approval event' do
        allow_any_instance_of(ServiceBot::NotificationsWorker).to receive(:channel_id).and_return(1034)
        expect(worker).to receive(:track_approval_metrics).with(:sr_approval).once
        approval = scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, user_id: @agent.id, member_id: @requester.id })
        mocked_response_hash = scoped_single_approval_response(response: approval)
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        worker.send(:collaborator_approval, approval[:id], { approver_id: @agent.id })
      end
    end

    context 'when approval not available for user' do
      it 'should response be nil' do
        mocked_response_hash = scoped_single_approval_response(response: {})
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        allow_any_instance_of(ServiceBot::NotificationsWorker).to receive(:channel_id).and_return(1034)
        response = worker.send(:collaborator_approval, 123, { approver_id: @agent.id })
        expect(response).to be(nil)
      end
    end
  end

  def msteams_installed_app
    application_id = Integrations::Application.find_by(name: 'msteams')&.id || 35
    @ms_config = { inputs: { app_name: 'msteams', tenant_id: '6cdfee3a-1922-41c3-8e74-f4ae694fae8a', channel_id: 1094 } }
    installed_application = FactoryBot.build(:installed_application, application_id: application_id, account_id: @account.id, configs: @ms_config)
    installed_application
  end

  def ticket_status_name
    Helpdesk::TicketStatus.status_names_from_cache(Account.current).to_h
  end
end

# frozen_string_literal: true
require 'spec_helper'
require_relative './ticket_notification_expected_payload_helper.rb'

RSpec.describe ServiceBot::Msteams::Notifications::TicketUpdateNotification do
  include TicketHelper
  include Itil::ApprovalHelper
  include TicketNotificationExpectedPayloadHelper
  include RolesHelper
  include ClientHelper

  let(:obj) { described_class }

  before_all do
    @requester = add_new_user(@account, { active: true })
    manage_user_role = create_role(name: Faker::Name.name, privilege_list: %w(manage_tickets reply_ticket view_admin create_changes edit_changes))
    @agent = add_test_agent(@account, role: manage_user_role.id)
    @account.main_portal_from_cache.make_current
  end

  describe '#ticket_agent_update' do
    context 'when ticket available for user' do
      it 'sends ticket card' do
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once

        @agent.make_current
        ticket = create_ticket(ticket_type: 'Service Request')
        ticket_notification = obj.new({ ticket: ticket, message: "test_message" })
        message_payload = ticket_notification.send(:payload)
        expect(message_payload).to eq(expected_payload(params: { notification_type: :ticket, ticket: ticket }))
        ticket_notification.call
      end
    end

    context 'when approval is requested for ticket' do
      it 'sends ticket card with approval status button enabled' do
        @agent.make_current
        requested_approval = create_service_request_approval(approvable: create_ticket(ticket_type: 'Service Request'), member_id: @agent.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        ticket = requested_approval.approvable
        ticket_notification = obj.new({ ticket: ticket, message: "test_message" })
        message_payload = ticket_notification.send(:payload)
        expect(message_payload).to eq(expected_payload(params: { notification_type: :ticket_with_approval_status_action, ticket: ticket }))
      end
    end

    context 'when account mode is MSP', account_mode: :msp do
      before do
        allow(User).to receive(:current).and_return(@agent)
      end

      it 'sends ticket card with proper portal link' do
        ticket = create_ticket
        expected_ticket_url = "https://#{@agent.portal_host}/support/tickets/#{ticket.display_id}"

        allow(ServiceBot::Actions::PostMessage).to receive(:new).and_wrap_original do |original_method, **kwargs|
          payload_body = kwargs[:payload][:body]['MS_TEAMS']['card_info']['body']
          ticket_link_text = payload_body[1]['items'][0]['columns'][0]['items'][0]['text']

          expect(ticket_link_text).to include(expected_ticket_url)

          original_method.call(**kwargs)
        end

        obj.new(ticket: ticket, message: "test_message").call
      end
    end
  end

  describe '#ticket_property_update' do
    context 'when ticket available for user and both status and priority changed' do
      it 'sends proper response' do
        @agent.make_current
        ticket = create_ticket({ status: 1, requester_id: @requester.id, responder_id: @agent.id })
        notification_worker = ServiceBot::NotificationsWorker.new()
        _update_property, transition_states = notification_worker.send(:construct_property_message, { status: [2, 3], priority: [2, 3] })
        ticket_notification = obj.new({ ticket: ticket, message: "test_message", arguments: transition_states })
        message_payload = ticket_notification.send(:payload)
        expect(message_payload).to eq(expected_payload(params: { notification_type: :ticket_property_update, ticket: ticket, transition_states: transition_states }))
      end
    end

    context 'when ticket available for user and only priority changed' do
      it 'sends proper response' do
        @agent.make_current
        ticket = create_ticket({ status: 1, requester_id: @requester.id, responder_id: @agent.id })
        notification_worker = ServiceBot::NotificationsWorker.new()
        _update_property, transition_states = notification_worker.send(:construct_property_message, { priority: [2, 3] })
        ticket_notification = obj.new({ ticket: ticket, message: "test_message", arguments: transition_states })
        message_payload = ticket_notification.send(:payload)
        expect(message_payload).to eq(expected_payload(params: { notification_type: :ticket_property_update, ticket: ticket, transition_states: transition_states }))
      end
    end

    context 'when ticket available for user and only status changed' do
      it 'sends proper response' do
        @agent.make_current
        ticket = create_ticket({ status: 1, requester_id: @requester.id, responder_id: @agent.id })
        notification_worker = ServiceBot::NotificationsWorker.new()
        _update_property, transition_states = notification_worker.send(:construct_property_message, { status: [2, 3] })
        ticket_notification = obj.new({ ticket: ticket, message: "test_message", arguments: transition_states })
        message_payload = ticket_notification.send(:payload)
        expect(message_payload).to eq(expected_payload(params: { notification_type: :ticket_property_update, ticket: ticket, transition_states: transition_states }))
      end
    end
  end

  context 'when locale changed to user specific' do
    it 'translates the results in selected language for ticket notification' do
      I18n.locale = "de"
      @agent.make_current
      ticket = create_ticket
      ticket_notification = obj.new({ ticket: ticket, message: "test_message" })
      message_payload = ticket_notification.send(:payload)
      expect(message_payload).to eq(expected_payload(params: { notification_type: :ticket_translate, ticket: ticket }))
    ensure
      I18n.locale = I18n.default_locale
    end

    it 'translates the results in selected language for ticket status change' do
      I18n.locale = "de"
      @agent.make_current
      ticket = create_ticket
      ticket_notification = obj.new({ ticket: ticket, message: I18n.t('answer_bot.ticket_status_change',  status: ticket_status_name[ticket.status] )})
      message_payload = ticket_notification.send(:notify_params)
      expect(message_payload[:meta][:message]).to eq("Ihr Ticket wurde als **Offen** markiert ")
    ensure
      I18n.locale = I18n.default_locale
    end
  end

  describe '#payload' do
    let(:ticket) { double('Ticket', service_request?: false) }
    let(:params) { { channel_context: { fs_request_id: 'abc-123', user_email: 'abc@example.com' } }.with_indifferent_access }
    subject(:handler) { described_class.new(message: 'test message', ticket: ticket, arguments: { status: 'open', priority: 'high' }, user_email: 'abc@example.com', params: params) }

    before do
      allow(handler).to receive(:notify_params).and_return({ some_key: 'some_value' })
    end

    context 'when mee_msteams_streaming? is true' do
      before do
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(true)
        allow(handler).to receive(:dm_or_streaming_payload).and_return(:streaming_payload_result)
      end

      it 'calls dm_or_streaming_payload and returns its result' do
        expect(handler.send(:payload)).to eq(:streaming_payload_result)
      end
    end

    context 'when mee_msteams_streaming? is false' do
      before do
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)
        allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:teams_dm_payload).and_return(:dm_payload_result)
      end

      it 'builds and returns teams_dm_payload from MessagePayloadFactory' do
        expect(handler.send(:payload)).to eq(:dm_payload_result)
      end
    end
  end

  private

  def create_portal(portal_url = "#{Faker::Internet.domain_name}.com")
    allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
    allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
    portal = Portal.new({name: "#{Faker::Lorem.words(number: 1)}", account_id: @account.id, portal_url: portal_url})
    portal.save!
    portal.reload
  end
end

# frozen_string_literal: true
require 'spec_helper'
require_relative './ticket_notification_expected_payload_helper.rb'

RSpec.describe ServiceBot::Msteams::Notifications::TicketStatusChangeNotification do
  include TicketHelper
  include TicketNotificationExpectedPayloadHelper

  let(:obj) { described_class }

  before_all do
    @requester = add_new_user(@account, { active: true })
    @account.main_portal_from_cache.make_current
  end

  context 'when ticket status changed' do
    it 'sends proper response to requester' do
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once

      @requester.make_current
      ticket = create_ticket({ status: 2, requester_id: @requester.id })
      message = "#{I18n.t('answer_bot.ticket_status_change',  status: ticket.ticket_status.name )}"
      ticket_notification = obj.new({ object: ticket, message: message })
      ticket_notification.call
      message_payload = ticket_notification.send(:payload)
      expect(message_payload).to eq(expected_payload(params: { notification_type: :ticket_status_change, ticket: ticket, message: message }))
    end

    it 'sends proper response to agent' do
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once

      @agent.make_current
      ticket = create_ticket({ status: 2, requester_id: @requester.id })
      message = "#{I18n.t('answer_bot.ticket_status_change',  status: ticket.ticket_status.name )}"
      ticket_notification = obj.new({ object: ticket, message: message })
      ticket_notification.call
      message_payload = ticket_notification.send(:payload)
      expect(message_payload).to eq(expected_payload(params: { notification_type: :ticket_status_change, ticket: ticket, message: message }))
    end
  end
end

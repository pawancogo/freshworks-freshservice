# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('components/service_bot/spec/helpers/servicebot_mappings_helper.rb')
require_relative './../ticket_notification_expected_payload_helper.rb'

RSpec.describe ServiceBot::Msteams::Notifications::Group::TicketPropertyUpdate do
  include TicketHelper
  include TicketNotificationExpectedPayloadHelper
  include ServicebotMappingsHelper
  include GroupHelper

  let(:obj) { described_class }

  before_all do
    @requester = add_new_user(@account, { active: true })
    @agent = add_test_agent(@account, { role: @account.roles.find_by(name: 'Admin')&.id })
    @account.main_portal_from_cache.make_current
    @user_name = @agent.first_name(strip: true)
  end

  describe '#Incident ticket update notification' do
    context 'when group channel association exist and both status and priority changed' do
      it 'sends notification to the channel associated to group' do
        @agent.make_current
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        group_channel_mapping = create_servicebot_mapping(@account, { channel: :msteams })
        ticket = create_ticket({ status: 1, requester_id: @requester.id, responder_id: @agent.id }, group_channel_mapping.group)
        message = "**#{@user_name}** changed status from **Open** to **Pending** and priority from **Medium** to **High** "
        ticket_notification = obj.new(params: { object_id: ticket.id, options: {
          event_performer: @user_name,
          properties: {
            status: [ticket_status_key_by_name('open'), ticket_status_key_by_name('pending')],
            priority: [ticket_priority_key_by_name(:medium), ticket_priority_key_by_name(:high)]
          }
        } })
        message_payload = ticket_notification.send(:payload)
        expect(message_payload).to eq(expected_group_payload(params: { notification_type: :ticket_status_change, ticket: ticket, group_id: group_channel_mapping[:external_group_id],
                                                                        message: message, scope: 'GROUP' }))
        ticket_notification.call
      end
    end

    context 'when group channel association exist and status changed' do
      it 'sends ticket update notification to the channel associated to group' do
        @agent.make_current
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        group_channel_mapping = create_servicebot_mapping(@account, { channel: :msteams })
        ticket = create_ticket({ status: 1, requester_id: @requester.id, responder_id: @agent.id }, group_channel_mapping.group)
        # message = "**#{@user_name}** updated the ticket **Status** "
        message = "**#{@user_name}** changed status from **Open** to **Pending**"
        ticket_notification = obj.new(params: { object_id: ticket.id, options: {
          event_performer: @user_name,
          properties: { status: [ticket_status_key_by_name('open'), ticket_status_key_by_name('pending')] }
        } })
        message_payload = ticket_notification.send(:payload)
        expect(message_payload).to eq(expected_group_payload(params: { notification_type: :ticket_status_change, ticket: ticket, group_id: group_channel_mapping[:external_group_id],
                                                                        message: message, scope: 'GROUP'  }))
        ticket_notification.call
      end
    end

    context 'when group channel association exist and priority changed' do
      it 'sends ticket update notification to the channel associated to group' do
        @agent.make_current
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        group_channel_mapping = create_servicebot_mapping(@account, { channel: :msteams })
        ticket = create_ticket({ status: 1, requester_id: @requester.id, responder_id: @agent.id }, group_channel_mapping.group)
        message = "**#{@user_name}** changed priority from **Medium** to **High** "
        ticket_notification = obj.new(params: { object_id: ticket.id, options: {
          event_performer: @user_name,
          properties: {
            priority: [ticket_priority_key_by_name(:medium), ticket_priority_key_by_name(:high)],
            status: nil
          }
        } })
        message_payload = ticket_notification.send(:payload)
        expect(message_payload).to eq(expected_group_payload(params: { notification_type: :ticket_status_change, ticket: ticket, group_id: group_channel_mapping[:external_group_id],
                                                                        message: message, scope: 'GROUP' }))
        ticket_notification.call
      end
    end
  end

  describe '#Service request ticket update notification for group channels' do
    context 'when group channel association exist and both status and priority changed' do
      it 'sends ticket update notification to the channel associated to group' do
        @agent.make_current
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        group_channel_mapping = create_servicebot_mapping(@account, { channel: :msteams })
        ticket = create_ticket({ status: 1, requester_id: @requester.id, responder_id: @agent.id, ticket_type: 'Service Request' }, group_channel_mapping.group)
        message = "**#{@user_name}** changed status from **Open** to **Pending** and priority from **Medium** to **High** "
        ticket_notification = obj.new(params: { object_id: ticket.id, options: {
          event_performer: @user_name,
          properties: {
            status: [ticket_status_key_by_name('open'), ticket_status_key_by_name('pending')],
            priority: [ticket_priority_key_by_name(:medium), ticket_priority_key_by_name(:high)]
          }
        } })
        message_payload = ticket_notification.send(:payload)
        expect(message_payload).to eq(expected_group_payload(params: { notification_type: :ticket_status_change, ticket: ticket, group_id: group_channel_mapping[:external_group_id],
                                                                        message: message, scope: 'GROUP' }))
        ticket_notification.call
      end
    end
  end

  def ticket_status_key_by_name(ticket_status)
    Helpdesk::TicketStatus.status_keys_by_name(Account.current)[ticket_status]
  end

  def ticket_priority_key_by_name(name)
    TicketConstants::PRIORITY_KEYS_BY_TOKEN[name]
  end
end

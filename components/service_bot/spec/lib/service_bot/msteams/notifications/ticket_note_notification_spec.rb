# frozen_string_literal: true
require 'spec_helper'
require_relative './ticket_notification_expected_payload_helper.rb'

RSpec.describe ServiceBot::Msteams::Notifications::TicketNoteNotification do
  include TicketHelper
  include Itil::ApprovalHelper
  include NoteHelper
  include TicketNotificationExpectedPayloadHelper

  let(:obj) { described_class }

  before_all do
    @account.main_portal_from_cache.make_current
  end

  before do
    @requester = add_new_user(@account, { active: true })
    @agent = add_test_agent(@account, { role: @account.roles.find_by(name: 'Admin')&.id })
  end

  describe '#ticket_note_requester' do
    context 'when note ticket available for user' do
      it 'sends proper response' do
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once

        @requester.make_current
        ticket = create_ticket({ status: 1, requester_id: @requester.id })
        ticket_note = create_note({ source: ticket.source, ticket_id: ticket.id, user_id: @requester.id })
        message = I18n.t('answer_bot.ticket_note_requester',  user_name: @requester.first_name(strip: true) )
        ticket_notification = obj.new({ object: ticket_note, message: message })
        ticket_notification.call
        message_payload = ticket_notification.send(:payload)
        expect(message_payload).to eq(expected_payload(params: { notification_type: :ticket_note, ticket: ticket, message: message, note_type: 'Comment' }))
      end
    end
  end

  describe '#ticket_note_agent' do
    context 'when note ticket available for user' do
      it 'sends proper response which coming from email source' do
        @requester.make_current
        ticket = create_ticket({ status: 1, requester_id: @requester.id })
        ticket_note = create_note({ source: 0, ticket_id: ticket.id, user_id: @agent.id })
        message = I18n.t('answer_bot.ticket_note_reply',  user_name: @agent.first_name(strip: true) )
        ticket_notification = obj.new({ object: ticket_note, message: message, arguments: { note_type: :reply } })
        message_payload = ticket_notification.send(:payload)
        expect(message_payload).to eq(expected_payload(params: { notification_type: :ticket_note, ticket: ticket, message: message, note_type: I18n.t("answer_bot.templates.reply_note")}))
      end

      it 'sends proper response which coming from note source and note is private' do
        @requester.make_current
        ticket = create_ticket({ status: 1, requester_id: @requester.id })
        ticket_note = create_note({ source: 2, ticket_id: ticket.id, user_id: @agent.id, private: true })
        message = I18n.t('answer_bot.ticket_note_private',  user_name: @agent.first_name(strip: true) )
        ticket_notification = obj.new({ object: ticket_note, message: message, arguments: { note_type: :private } })
        message_payload = ticket_notification.send(:payload)
        expect(message_payload).to eq(expected_payload(params: { notification_type: :ticket_note, ticket: ticket, message: message, note_type: I18n.t("answer_bot.templates.private_note") }))
      end

      it 'sends proper response which coming from note source and note is public' do
        @requester.make_current
        ticket = create_ticket({ status: 1, requester_id: @requester.id })
        ticket_note = create_note({ source: 2, ticket_id: ticket.id, user_id: @agent.id })
        ticket_note.incoming = false
        ticket_note.save!
        message = I18n.t('answer_bot.ticket_note_public',  user_name: @agent.first_name(strip: true) )
        ticket_notification = obj.new({ object: ticket_note, message: message, arguments: { note_type: :public } })
        message_payload = ticket_notification.send(:payload)
        expect(message_payload).to eq(expected_payload(params: { notification_type: :ticket_note, ticket: ticket, message: message, note_type: I18n.t("answer_bot.templates.public_note") }))
      end
    end
  end
end

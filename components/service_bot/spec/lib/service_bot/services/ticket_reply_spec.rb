# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Services::TicketReply do
  include TicketHelper

  context 'when agent adds a reply' do
    it 'adds a reply' do
      @agent.make_current
      ticket = create_ticket
      params = { note_body_attributes: { body_html: 'test reply 1234 - 1' } }
      expect(ServiceBot::Services::TicketReply.new(ticket: ticket, params: params, channel_type: 'SLACK').execute).to be true

    end
  end

  context 'when reqester adds a reply' do
    it 'adds a public note' do
      add_new_user(@account).make_current
      ticket = create_ticket
      params = { note_body_attributes: { body_html: 'test reply 1234 - 1' } }
      expect(ServiceBot::Services::TicketReply.new(ticket: ticket, params: params, channel_type: 'SLACK').execute).to be true
    end

    it 'adds a public note with attachments if present and the flag is enabled' do
      add_new_user(@account).make_current
      ticket = create_ticket
      params = { note_body_attributes: { body_html: 'test reply 1234 - 1' } }
      allow_any_instance_of(Account).to receive(:mee_multi_modal_support?).and_return(true)
      expect(ServiceBot::Services::TicketReply.new(ticket: ticket, params: params, channel_type: 'SLACK', attachments: {}).execute).to be true
    end
  end

  context 'when agent adds reply to archived ticket' do
    it 'should fail the validation and give relevant error' do
      allow(Config).to receive(:archival).and_return(Config.new({config: {archive_ticket_after: 0}}))
      allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
      allow_any_instance_of(Account).to receive(:old_tickets_archived?).and_return(true)
      add_new_user(@account).make_current
      ticket = create_ticket({ status: 5})
      Archive::TicketWorker.new.perform(ticket_id: ticket.id)
      archived_ticket = Account.current.archived_tickets.find_by(display_id: ticket.display_id)
      params = { note_body_attributes: { body_html: 'test reply for archived ticket' } }
      ticket_reply_obj = described_class.new(ticket: archived_ticket, params: params, channel_type: 'SLACK')
      expect(ticket_reply_obj.valid?).to be_falsey
      expect(ticket_reply_obj.errors.messages[:base].first).to eq(ErrorConstants::ERROR_MESSAGES[:cant_perform_action_on_archived_ticket])
    end

    it 'should adds a reply to normal ticket with archival feature enabled' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
      ticket = create_ticket
      params = { note_body_attributes: { body_html: 'test reply for archived ticket' } }
      ticket_reply_obj = described_class.new(ticket: ticket, params: params, channel_type: 'SLACK')
      expect(ticket_reply_obj.execute).to be true
      expect(ticket_reply_obj.valid?).to be true
    end

    context 'when current user is requester and channel type is slack' do
      it 'should fail the validation and give relevant error' do
        add_new_user(@account).make_current
        ticket = create_ticket
        params = { note_body_attributes: { body_html: 'test reply 1234 - 1' } }
        object = ServiceBot::Services::TicketReply.new(ticket: ticket, params: params, channel_type: 'SLACK')
        expect(object.valid?).to be_falsey
        expect(object.errors.messages[:base].first).to eq(I18n.t('integrations.slack_template.ticket.no_access'))
      end
    end

    context 'when current user is requester and channel type is msteams' do
      it 'should fail the validation and give relevant error' do
        add_new_user(@account).make_current
        ticket = create_ticket
        params = { note_body_attributes: { body_html: 'test reply 1234 - 1' } }
        object = ServiceBot::Services::TicketReply.new(ticket: ticket, params: params, channel_type: 'MS_TEAMS')
        expect(object.valid?).to be_falsey
        expect(object.errors.messages[:base].first).to eq(I18n.t('answer_bot.templates.ticket_no_access'))
      end
    end
  end
end

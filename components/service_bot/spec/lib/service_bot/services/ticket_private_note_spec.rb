# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Services::TicketPrivateNote do
  include TicketHelper

  let(:note_content) { Faker::Lorem.sentence }
  let(:params) { { note_body_attributes: { body_html: note_content } } }
  let(:ticket) { create_ticket }
  let(:obj) { described_class.new(ticket: ticket, params: params, channel_type: 'SLACK') }

  context 'when current user is agent' do
    context 'when agent has add private note privilege' do
      it 'should add private note to ticket successfully' do
        @agent.make_current
        allow(@agent).to receive(:privilege?).and_return(true)
        expect(obj.valid?).to be_truthy
        expect(obj.execute).to be true
        note = ticket.notes.last
        expect(note.user_id).to eq(@agent.id)
        expect(note.private).to eq(true)
        expect(note.incoming).to eq(false)
        expect(note.source).to eq(Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'])
        expect(note.note_body.body).to eq(note_content)
      end
    end

    context 'when agent does not have private note privilege' do
      it 'should fail the validation and give relevant error' do
        @agent.make_current
        allow(@agent).to receive(:privilege?).and_return(false)
        expect(obj.valid?).to be_falsey
        expect(obj.errors.messages[:base].first).to eq(I18n.t('integrations.slack_template.ticket.no_access'))
      end
    end

    context 'when agent adds private note to archived ticket' do
      it 'should fail the validation and give relevant error' do
        allow(Config).to receive(:archival).and_return(Config.new({config: {archive_ticket_after: 0}}))
        allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
        allow_any_instance_of(Account).to receive(:old_tickets_archived?).and_return(true)
        archival_ticket = create_ticket({ status: 5})
        Archive::TicketWorker.new.perform(ticket_id: archival_ticket.id)
        archival_ticket = Account.current.archived_tickets.find_by(display_id: archival_ticket.display_id)
        private_note_obj = described_class.new(ticket: archival_ticket, params: params, channel_type: 'SLACK')
        @agent.make_current
        expect(private_note_obj.valid?).to be_falsey
        expect(private_note_obj.errors.messages[:base].first).to eq(ErrorConstants::ERROR_MESSAGES[:cant_perform_action_on_archived_ticket])
      end

      it 'should add private note to ticket successfully with archival flag enabled' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
        allow(@agent).to receive(:privilege?).and_return(true)
        expect(obj.valid?).to be_truthy
        expect(obj.execute).to be true
        note = ticket.notes.last
        expect(note.user_id).to eq(@agent.id)
        expect(note.private).to eq(true)
        expect(note.note_body.body).to eq(note_content)
      end
    end
  end

  context 'when current user is requester and channel type is slack' do
    it 'should fail the validation and give relevant error' do
      add_new_user(@account).make_current
      expect(obj.valid?).to be_falsey
      expect(obj.errors.messages[:base].first).to eq(I18n.t('integrations.slack_template.ticket.no_access'))
    end
  end

  context 'when current user is requester and channel type is msteams' do
    it 'should fail the validation and give relevant error' do
      add_new_user(@account).make_current
      object = ServiceBot::Services::TicketPrivateNote.new(ticket: ticket, params: params, channel_type: 'MS_TEAMS')
      expect(object.valid?).to be_falsey
      expect(object.errors.messages[:base].first).to eq(I18n.t('answer_bot.templates.ticket_no_access'))
    end
  end
end

# frozen_string_literal: true
require_relative '../../spec_helper'

describe Helpdesk::Note, '#body for feedback notes', type: :model do
  include GroupHelper
  include TicketHelper
  include NoteHelper

  before_all do
    @account.make_current
  end

  let(:user) do
    add_test_agent(@account, { role: @account.roles.find_by(name: 'Admin')&.id })
  end

  describe 'with csat_survey_serv' do
    let(:ticket) { create_ticket({ requester_id: user.id, status: 5 }, create_group(@account, { name: 'Support' })) }

    before do
      allow_any_instance_of(Account).to receive(:csat_survey_serv?).and_return(true)
    end

    it 'returns not_given when feedback body is blank' do
      note = create_note({ source: 5, ticket_id: ticket.id, user_id: user.id, body: nil })
      note.note_body.update!(body: nil)
      expect(note.body).to eql(I18n.t('not_given'))
    end

    it 'returns parsed plain text when feedback body contains html' do
      note = create_note({ source: 5, ticket_id: ticket.id, user_id: user.id, body: '<div>hello <b>world</b></div>' })
      expect(note.body).to eql('hello world')
    end

    it 'returns body as-is when feedback body is plain text' do
      note = create_note({ source: 5, ticket_id: ticket.id, user_id: user.id, body: 'plain feedback text' })
      expect(note.body).to eql('plain feedback text')
    end
  end

  describe 'without csat_survey_serv' do
    let(:ticket) { create_ticket({ requester_id: user.id, status: 5 }, create_group(@account, { name: 'Support' })) }

    before do
      allow_any_instance_of(Account).to receive(:csat_survey_serv?).and_return(false)
    end

    it 'returns raw body content without html parsing' do
      note = create_note({ source: 5, ticket_id: ticket.id, user_id: user.id, body: '<div>hello <b>world</b></div>' })
      expect(note.body).to eql('<div>hello <b>world</b></div>')
    end
  end

  describe 'when Account.current is nil' do
    let(:ticket) { create_ticket({ requester_id: user.id, status: 5 }, create_group(@account, { name: 'Support' })) }

    it 'returns raw body content without html parsing' do
      note = create_note({ source: 5, ticket_id: ticket.id, user_id: user.id, body: '<div>hello <b>world</b></div>' })
      allow(Account).to receive(:current).and_return(nil)
      expect(note.body).to eql('<div>hello <b>world</b></div>')
    end
  end
end

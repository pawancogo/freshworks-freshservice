# frozen_string_literal: true
require_relative '../../spec_helper'

describe Helpdesk::NoteDrop do
  include GroupHelper
  include TicketHelper
  include SurveysHelper
  include NoteHelper
  setup :activate_authlogic
  before_all do
    @account.make_current
  end
  let(:test_ticket) { create_ticket({status: 2}, create_group(@account, {name: 'Note drop'})) }
  let(:survey) { create_dummy_survey({user_id: @agent.id}) }
  let(:survey_result) { create_survey_result({ ticket_id: test_ticket.id, survey_id: survey.id, rating: 4 }) }
  let(:cc_emails) { [Faker::Internet.email, Faker::Internet.email] }
  let(:ticket_note) { create_note({ source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'], ticket_id: test_ticket.id, user_id: @agent.id, body: '<br>12345<br>', cc_emails: cc_emails, attachments: [{resource: fixture_file_upload('index.jpeg', 'image/jpeg')}] }) }
  let(:survey_remark) { create_survey_remark(survey_result.id, { note_id: ticket_note.id }) }

  it 'should return id of the note' do
    note_drop = described_class.new(ticket_note)
    expect(note_drop.id).to eq(ticket_note.id)
  end

  it 'should return the note user' do
    note_drop = described_class.new(ticket_note)
    expect(note_drop.user).to eq(@agent)
  end

  it 'should return the note commenter' do
    note_drop = described_class.new(ticket_note)
    expect(note_drop.commenter).to eq(@agent)
  end

  it 'should return the ticket of the note' do
    note_drop = described_class.new(ticket_note)
    expect(note_drop.note_ticket).to eq(ticket_note.notable)
  end

  it 'should return the description of the note' do
    note_drop = described_class.new(ticket_note)
    expect(note_drop.description).to eq(ticket_note.body_html)
  end

  it 'should return the description_text of the note' do
    note_drop = described_class.new(ticket_note)
    expect(note_drop.description_text).to eq(ticket_note.body_html)
  end

  it 'should return the body of the note' do
    note_drop = described_class.new(ticket_note)
    expect(note_drop.body).to eq(ticket_note.liquidize_body)
  end

  it 'should return the body_text of the note' do
    note_drop = described_class.new(ticket_note)
    expect(ticket_note.body_html).to include(note_drop.body_text)
  end

  it 'should return the created_on of the note' do
    note_drop = described_class.new(ticket_note)
    expect(note_drop.created_on).to eq(ticket_note.created_at)
  end

  it 'should return the attachments of the note' do
    note_drop = described_class.new(ticket_note)
    expect(note_drop.attachments).to eq(ticket_note.all_attachments)
  end

  it 'should return the created_on of the note' do
    note_drop = described_class.new(ticket_note)
    expect(note_drop.created_on).to eq(ticket_note.created_at)
  end

  it 'should return the cloud_files of the note' do
    note_drop = described_class.new(ticket_note)
    expect(note_drop.cloud_files).to eq(ticket_note.cloud_files)
  end

  it 'should return the survey_result rating of the note' do
    survey_remark
    note_drop = described_class.new(ticket_note)
    expect(note_drop.survey_result).to eq(survey_result.rating)
  end

  it 'should return the cc_content of the note' do
    note_drop = described_class.new(ticket_note)
    expect(note_drop.cc_content).to include(cc_emails.join(', '))
  end
end

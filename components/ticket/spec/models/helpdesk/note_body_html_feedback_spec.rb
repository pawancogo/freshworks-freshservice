# frozen_string_literal: true
require_relative '../../spec_helper'

describe Helpdesk::Note, '#body_html for survey_serv feedback notes', type: :model do
  include GroupHelper
  include TicketHelper
  include NoteHelper
  include SurveysHelper

  before_all do
    @account.make_current
  end

  let(:user) do
    add_test_agent(@account, { role: @account.roles.find_by(name: 'Admin')&.id })
  end

  let(:ticket) { create_ticket({ requester_id: user.id, status: 5 }, create_group(@account, { name: 'Support' })) }
  let(:requester_name) { user.name }
  let(:stored_body) { "#{requester_name} has submitted the survey response" }
  let(:stored_body_html) { "<div>#{stored_body}</div>" }

  it 'returns stored body_html when survey_result is nil and note_body has content' do
    note = create_note({ source: 5, ticket_id: ticket.id, user_id: user.id, body: stored_body })
    allow(note).to receive(:survey_result).and_return(nil)
    expect(note.body_html).to eql(stored_body_html)
  end

  it 'returns stored body_html when survey_result has no survey (survey_serv native survey)' do
    note = create_note({ source: 5, ticket_id: ticket.id, user_id: user.id, body: stored_body })
    sr_result = create_survey_result({ user_id: user.id, survey_id: nil, ticket_id: ticket.id })
    allow(note).to receive(:survey_result).and_return(sr_result)
    expect(note.body_html).to eql(stored_body_html)
  end

  it 'returns stored body_html even when remark_note_id is set after note creation (race condition scenario)' do
    note = create_note({ source: 5, ticket_id: ticket.id, user_id: user.id, body: stored_body })
    sr_result = create_survey_result({ user_id: user.id, survey_id: nil, ticket_id: ticket.id })
    sr_result.update!(remark_note_id: note.id)
    note.reload
    expect(note.body_html).to eql(stored_body_html)
  end

  it 'falls back to dynamic I18n Requester when stored body_html is blank and survey_result is nil' do
    note = create_note({ source: 5, ticket_id: ticket.id, user_id: user.id, body: nil })
    note.note_body.update!(body_html: nil)
    allow(note).to receive(:survey_result).and_return(nil)
    expected = "<div>#{I18n.t('support.tickets.ticket_survey.requester_feedback', requester_name: I18n.t('module_names.Requester'))}</div>"
    expect(note.body_html).to eql(expected)
  end

  it 'falls back to dynamic I18n Requester when stored body_html is empty string' do
    note = create_note({ source: 5, ticket_id: ticket.id, user_id: user.id, body: '' })
    note.note_body.update!(body_html: '')
    allow(note).to receive(:survey_result).and_return(nil)
    expected = "<div>#{I18n.t('support.tickets.ticket_survey.requester_feedback', requester_name: I18n.t('module_names.Requester'))}</div>"
    expect(note.body_html).to eql(expected)
  end

  it 'falls back to dynamic requester_name from ticket when stored body_html is blank but survey_result exists' do
    note = create_note({ source: 5, ticket_id: ticket.id, user_id: user.id, body: nil })
    note.note_body.update!(body_html: nil)
    sr_result = create_survey_result({ user_id: user.id, survey_id: nil, ticket_id: ticket.id })
    allow(note).to receive(:survey_result).and_return(sr_result)
    expected = "<div>#{I18n.t('support.tickets.ticket_survey.requester_feedback', requester_name: sr_result.surveyable.requester_name)}</div>"
    expect(note.body_html).to eql(expected)
  end

  it 'falls back to dynamic requester_name when body_html is nil but body has content and survey is not migrated' do
    note = create_note({ source: 5, ticket_id: ticket.id, user_id: user.id, body: stored_body })
    note.note_body.update!(body_html: nil)
    note.reload
    sr_result = create_survey_result({ user_id: user.id, survey_id: nil, ticket_id: ticket.id })
    allow(note).to receive(:survey_result).and_return(sr_result)
    expected = "<div>#{I18n.t('support.tickets.ticket_survey.requester_feedback', requester_name: sr_result.surveyable.requester_name)}</div>"
    expect(note.body_html).to eql(expected)
  end

  it 'returns nil when note_body is nil and survey is migrated with feedback body' do
    note = create_note({ source: 5, ticket_id: ticket.id, user_id: user.id, body: stored_body })
    survey = create_migrated_survey({ user_id: user.id })
    sr_result = create_survey_result({ user_id: user.id, survey_id: survey.id })
    allow(note).to receive(:survey_result).and_return(sr_result)
    allow(note).to receive(:note_body).and_return(nil)
    allow(note).to receive(:body).and_return(stored_body)
    expect(note.body_html).to be_nil
  end

end

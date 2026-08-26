# frozen_string_literal: true
require 'spec_helper'
require_relative './conversations_expected_payload_helper.rb'
require_relative './conversations_payload_params_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Msteams::RecentConversations do
  include GroupHelper
  include NoteHelper
  include Itil::ApprovalHelper
  include TicketHelper
  include ConversationsExpectedPayloadHelper
  include ConversationsPayloadParamsHelper
  include ServiceBot::Actions::ButtonAccessHelper

  before do
    @agent.make_current
    @user = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id})
    Account.current.main_portal_from_cache.make_current

  end

  def expected_conversations(user_name, date, body)
    [
      {
        "name": user_name,
        "created_at": date,
        "comments": body,
        "is_private": false,
        "read_less_comments": body.to_s.truncate(250, separator: '').presence
      }

    ]
  end

  def date(node_date)
    (1.year.ago > node_date) ? node_date.strftime('%a, %Y, %b %-d %l:%M %p') : node_date.strftime('%a, %b %-d %l:%M %p')
  end

  context 'when note source is email or note' do
    it 'returns the items conversation' do
      ticket = create_ticket({requester_id: @user.id, status: 5 }, create_group(@account, {name: 'Support'}))
      note = create_note({source: 2, ticket_id: ticket.id, user_id: @user.id, body: 'Earth is the planet where we live. It is the third planet among the eight planets of Sun and fifth largest among them. It is the only planet where human and other species can live. Essential substances like air, water and land supports life on earth. Earth is made of rocks and came into existence billions of year ago.Earth is the planet where we live. It is the third planet among the eight planets of Sun and fifth largest among them. It is the only planet where human and other species can live. Essential substances like air, water and land supports life on earth. Earth is made of rocks and came into existence billions of year ago.Earth is the planet where we live. It is the third planet among the eight planets of Sun and fifth largest among them. It is the only planet where human and other species can live. Essential substances like air, water and land supports life on earth. Earth is made of rocks and came into existence billions of year ago.Earth is the planet where we live. It is the third planet among the eight planets of Sun and fifth largest among them. It is the only planet where human and other species can live. Essential substances like air, water and land supports life on earth. Earth is made of rocks and came into existence billions of year ago.Earth is the planet where we live. It is the third planet among the eight planets of Sun and fifth largest among them. It is the only planet where human and other species can live. Essential substances like air, water and land supports life on earth. Earth is made of rocks and came into existence billions of year ago.'})
      conversation_data = ServiceBot::ExperienceHandler::Msteams::RecentConversations.new(notes: [ticket.notes[1]]).recent_conversations
      expect(expected_conversations(@user.name, date(note.created_at), note.body )).to eq(conversation_data)
    end
  end
  context 'when note date years ago' do
    it 'returns the date with year' do
      ticket = create_ticket({requester_id: @user.id, status: 5 }, create_group(@account, {name: 'Support'}))
      note = create_note({source: 2, ticket_id: ticket.id, user_id: @user.id, body: 'happy', created_at:Time.now.utc.years_ago(1)})
      conversation_data = ServiceBot::ExperienceHandler::Msteams::RecentConversations.new(notes: [ticket.notes[1]]).recent_conversations
      expect(expected_conversations(@user.name, date(note.created_at), note.body)).to eq(conversation_data)
      expect(expected_conversations(@user.name, date(note.created_at), note.body).size).to eq(1)
    end
  end
  context 'when note source is not email or note' do
    it 'returns the empty collection' do
      conversation_data = ServiceBot::ExperienceHandler::Msteams::RecentConversations.new(notes: []).recent_conversations
      expect(conversation_data.size).to eq(0)
    end
  end
end

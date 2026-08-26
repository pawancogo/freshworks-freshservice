# frozen_string_literal: true
require 'spec_helper'
require_relative './change_conversation_msteams_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Msteams::Change::OpenChangeConversationForm do
  include Itil::ChangeHelper
  include ChangeConversationMsteamsHelper

  before do
    @agent.make_current
  end

  describe '#call' do
    context 'when conversations are present to the given ticket id' do
      it 'opens open conversation form template' do
        change_ticket = create_change
        create_change_note(user_id: @agent.id, change_id: change_ticket.id)
        create_change_note(user_id: @agent.id, change_id: change_ticket.id)
        open_change_conversation_form = ServiceBot::ExperienceHandler::Msteams::Change::OpenChangeConversationForm.new(params: open_conversation_form_params({ ticket_id: change_ticket.display_id })).call
        expect(open_change_conversation_form.deep_symbolize_keys!).to eq(conversation_view_teams(change_ticket))
      end
    end

    context 'when user do not have access to the ticket' do
      it 'it will send error view' do
        requester = add_new_user(@account, { active: true })
        requester.make_current
        change_ticket = create_change
        open_change_conversation_form = ServiceBot::ExperienceHandler::Msteams::Change::OpenChangeConversationForm.new(params: open_conversation_form_params({ ticket_id: change_ticket.display_id })).call
        expect(open_change_conversation_form).to eq(no_access_to_reply)
      end
    end

    context 'when ticket is deleted' do
      it 'it will send error view' do
        open_change_conversation_form = ServiceBot::ExperienceHandler::Msteams::Change::OpenChangeConversationForm.new(params: open_conversation_form_params({ ticket_id: nil })).call
        expect(open_change_conversation_form).to eq(no_ticket_view)
      end
    end

    context 'when conversations are not greater than 1' do
      it 'return nil' do
        change_ticket = create_change
        create_change_note(user_id: @agent.id, change_id: change_ticket.id, created_at: Time.now.utc.years_ago(1))
        open_change_conversation_form = ServiceBot::ExperienceHandler::Msteams::Change::OpenChangeConversationForm.new(params: open_conversation_form_params({ ticket_id: change_ticket.display_id }))
        expect(open_change_conversation_form.send(:height)).to eq(nil)
      end
    end
  end
end

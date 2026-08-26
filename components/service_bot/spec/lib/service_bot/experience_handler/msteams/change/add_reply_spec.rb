# frozen_string_literal: true

require 'spec_helper'
require_relative './change_conversation_msteams_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Msteams::Change::AddReply do
  include Itil::ChangeHelper
  include ChangeConversationMsteamsHelper

  before do
    @agent.make_current
  end

  describe '#call' do
    context 'when required params are sent' do
      it 'opens the conversation form' do
        change_ticket = create_change
        allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::Change::OpenChangeConversationForm).to receive(:call).and_return('change_form')
        ServiceBot::ExperienceHandler::Msteams::Change::AddReply.new(params: open_conversation_form_params({ticket_id: change_ticket.display_id, note_text: "new note22" })).call
      end
    end

    context 'when user not have proper access' do
      it 'send error view' do
        change_ticket = create_change
        allow_any_instance_of(ServiceBot::Actions::ButtonAccessHelper).to receive(:agent_change_access?).and_return(false)
        obj = ServiceBot::ExperienceHandler::Msteams::Change::AddReply.new(params: open_conversation_form_params({ticket_id: change_ticket.display_id, note_text: "new note22" })).call
        expect(obj).to eq(no_access_to_reply)
      end
    end

    context 'when note body is empty' do
      it 'does not create note' do
        change_ticket = create_change
        ServiceBot::ExperienceHandler::Msteams::Change::AddReply.new(params: open_conversation_form_params({ticket_id: change_ticket.display_id })).call
        expect(change_ticket.notes.size).to eq(0)
      end
    end

    context 'when reply access is not there for requester' do
      it 'sends ticket no access error message' do
        add_new_user(@account).make_current
        change_ticket = create_change
        add_reply = ServiceBot::ExperienceHandler::Msteams::Change::AddReply.new(params: open_conversation_form_params({ticket_id: change_ticket.display_id }))
        add_reply.call
        expect(add_reply.send(:reply_note).errors.full_messages.first).to eq(I18n.t('answer_bot.templates.ticket_no_access'))
      end
    end
  end
end

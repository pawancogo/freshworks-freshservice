# frozen_string_literal: true
require 'spec_helper'
require_relative './conversations_expected_payload_helper.rb'
require_relative './conversations_payload_params_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Msteams::Conversations::AddPrivateNote do
  include TicketHelper
  include ConversationsExpectedPayloadHelper
  include ConversationsPayloadParamsHelper
  include RolesHelper
  include NoteHelper

  before do
    @agent.make_current
    @ticket = create_ticket
  end

  describe '#call' do
    context 'when required params are sent' do
      it 'opens the conversation form' do
        open_conversation_form = ServiceBot::ExperienceHandler::Msteams::Conversations::AddPrivateNote.new(params: open_conversation_form_params({ticket_id: @ticket.display_id, note_text: "new note22", is_private_note: true, height: "medium"})).call
        expected_template = expected_payload(params: { payload_type: :open_conversation_with_updated_private_reply, ticket: @ticket, is_private_note: true, conversations_size: Helpdesk::Ticket.find(@ticket.id).notes.size, name: @agent.name}, width: "medium")
        expect(open_conversation_form).to eq(expected_template)
      end
    end

    context 'when required params are not sent' do
      context 'when user sends an empty private note' do
        it 'opens the conversation form with an error message' do
          add_private_note = ServiceBot::ExperienceHandler::Msteams::Conversations::AddPrivateNote.new(params: open_conversation_form_params({ticket_id: @ticket.display_id, is_private_note: true}))
          open_conversation_form = add_private_note.call
          expected_template = expected_payload(params: { payload_type: :open_conversation_form_with_error_message_teams, ticket: @ticket, is_private_note: true, message:  I18n.t('answer_bot.ticket_private_note_err'), conversations_size: Helpdesk::Ticket.find(@ticket.id).notes.size }, width: "medium")
          expect(open_conversation_form).to eq(expected_template)
        end
      end

      context 'when user does not have privilege' do
        it 'opens the conversation form with an error message' do
          agent_role = create_role({name: "view_contracts", privilege_list: %w(view_admin) })
          @new_agent = add_test_agent(@account, {role: agent_role.id})
          @new_agent.make_current
          add_private_note = ServiceBot::ExperienceHandler::Msteams::Conversations::AddPrivateNote.new(params: open_conversation_form_params({ticket_id: @ticket.display_id, is_private_note: true}))
          open_conversation_form = add_private_note.call
          expected_template = expected_payload(params: { payload_type: :error_case, ticket: @ticket, message:  I18n.t('answer_bot.templates.ticket_no_access'), conversations_size: Helpdesk::Ticket.find(@ticket.id).notes.size})
          expect(open_conversation_form).to eq(expected_template)
        end
      end
    end
  end
end

# frozen_string_literal: true

require 'spec_helper'
require_relative './conversations_expected_payload_helper.rb'
require_relative './conversations_payload_params_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Msteams::Conversations::AddTicketReply do
  include TicketHelper
  include RolesHelper
  include ConversationsExpectedPayloadHelper
  include ConversationsPayloadParamsHelper

  before do
    @ticket = create_ticket
    @agent.make_current
  end

  describe '#call' do
    context 'when required params are sent' do
      it 'opens the conversation form' do
        add_ticket_reply = ServiceBot::ExperienceHandler::Msteams::Conversations::AddTicketReply.new(params: open_conversation_form_params({ticket_id: @ticket.display_id, note_text: "new note22" })).call
        expected_template = expected_payload(params: { payload_type: :open_conversation_with_updated_reply, ticket: @ticket, conversations_size: Helpdesk::Ticket.find(@ticket.id).notes.size, name: @agent.name}, width: "medium")
        expect(add_ticket_reply).to eq(expected_template)
      end
    end

    context 'when required params are not sent' do
      context 'when user sends an empty note' do
        it 'opens the conversation form with an error message' do
          add_ticket_reply = ServiceBot::ExperienceHandler::Msteams::Conversations::AddTicketReply.new(params: open_conversation_form_params({ticket_id: @ticket.display_id}))
          open_conversation_form = add_ticket_reply.call
          expected_template = expected_payload(params: { payload_type: :open_conversation_form_with_error_message_teams, ticket: @ticket, conversations_size: Helpdesk::Ticket.find(@ticket.id).notes.size, message:  I18n.t('answer_bot.ticket_reply_err') }, width: "medium")
          expect(open_conversation_form).to eq(expected_template)
        end
      end

      context 'when user does not have privilege' do
        it 'opens the conversation form with an error message' do
          agent_role = create_role({name: "view_contracts", privilege_list: %w(view_admin) })
          @new_agent = add_test_agent(@account, {role: agent_role.id})
          @new_agent.make_current
          add_ticket_reply = ServiceBot::ExperienceHandler::Msteams::Conversations::AddTicketReply.new(params: open_conversation_form_params({ticket_id: @ticket.display_id}))
          open_conversation_form = add_ticket_reply.call
          expected_template = expected_payload(params: { payload_type: :error_case, ticket: @ticket, message: I18n.t('answer_bot.templates.ticket_no_access'), conversations_size: Helpdesk::Ticket.find(@ticket.id).notes.size})
          expect(open_conversation_form).to eq(expected_template)
        end
      end
    end
  end
end

# frozen_string_literal: true
require 'spec_helper'
require_relative './conversations_expected_payload_helper.rb'
require_relative './conversations_payload_params_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Msteams::Conversations::OpenConversationForm do
  include TicketHelper
  include NoteHelper
  include RolesHelper
  include ConversationsPayloadParamsHelper
  include ConversationsExpectedPayloadHelper
  include GroupHelper

  before do
    @agent.make_current
    @ticket = create_ticket
  end

  describe '#call' do
    context 'when conversations are present to the given ticket id' do
      it 'opens open conversation form template' do
        note1 = create_note({source: 2, ticket_id: @ticket.id, user_id: @agent.id, body: 'note 1'})
        note2 = create_note({source: 2, ticket_id: @ticket.id, user_id: @agent.id, body: 'note 2'})
        note3 = create_note({source: 2, ticket_id: @ticket.id, user_id: @agent.id, body: 'note 3'})
        open_conversation_form = ServiceBot::ExperienceHandler::Msteams::Conversations::OpenConversationForm.new(params: open_conversation_form_params({ticket_id: @ticket.display_id})).call
        expected_template = expected_payload(params: { payload_type: :open_conversation_form, ticket: @ticket, conversations_size: @ticket.notes.size, note1: note1, note2: note2, note3: note3, name: @agent.name}, width: "medium")
        expect(open_conversation_form).to eq(expected_template)
      end
    end

    context 'when conversations are present to the given archived ticket id' do
      it 'render error view for archived ticket' do
        agent_role = create_role({name: "view_contracts", privilege_list: %w(view_admin) })
        @new_agent = add_test_agent(@account, {role: agent_role.id})
        @new_agent.make_current
        allow(Config).to receive(:archival).and_return(Config.new({config: {archive_ticket_after: 0}}))
        allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
        allow_any_instance_of(Account).to receive(:old_tickets_archived?).and_return(true)
        allow_any_instance_of(User).to receive(:privileged_workspaces_groups_by_scope).and_return({ all: { ws: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, Workspace::PRIMARY_WORKSPACE_DISPLAY_ID ]}})
        archival_ticket = create_ticket(status: 5)
        Archive::TicketWorker.new.perform(ticket_id: archival_ticket.id)
        expected_template = expected_payload(params: { payload_type: :error_case, ticket: @ticket, message:  I18n.t('answer_bot.cant_perform_action_on_archived_ticket'), conversations_size: archival_ticket.notes.size})
        open_conversation_form = ServiceBot::ExperienceHandler::Msteams::Conversations::OpenConversationForm.new(params: open_conversation_form_params({ticket_id: archival_ticket.display_id})).call
        expect(open_conversation_form).to eq(expected_template)
      end
    end

    context 'when conversations are not present to the given ticket id' do
      it 'opens no recent conversation from template' do
        open_conversation_form = ServiceBot::ExperienceHandler::Msteams::Conversations::OpenConversationForm.new(params: open_conversation_form_params({ticket_id: @ticket.display_id})).call
        expected_template = expected_payload(params: { payload_type: :no_conversations_form, ticket: @ticket}, width: "medium")
        expect(open_conversation_form).to eq(expected_template)
      end
    end

    context 'when user does not have privilege to give reply' do
      it 'opens the conversation form with an error message' do
        agent_role = create_role({name: "view_contracts", privilege_list: %w(view_admin) })
        @new_agent = add_test_agent(@account, {role: agent_role.id})
        @new_agent.make_current
        open_conversation_form = ServiceBot::ExperienceHandler::Msteams::Conversations::OpenConversationForm.new(params: open_conversation_form_params({ticket_id: @ticket.display_id})).call
        expected_template = expected_payload(params: { payload_type: :error_case, ticket: @ticket, message: I18n.t('answer_bot.templates.ticket_no_access'), conversations_size:@ticket.notes.size})
        expect(open_conversation_form).to eq(expected_template)
      end
    end

    context 'when user does not have privilege to give private note' do
      it 'opens the conversation form with an error message' do
        agent_role = create_role({name: "view_contracts", privilege_list: %w(view_admin) })
        @new_agent = add_test_agent(@account, {role: agent_role.id})
        @new_agent.make_current
        open_conversation_form = ServiceBot::ExperienceHandler::Msteams::Conversations::OpenConversationForm.new(params: open_conversation_form_params({ticket_id: @ticket.display_id})).call
        expected_template = expected_payload(params: { payload_type: :error_case, ticket: @ticket, message: I18n.t('answer_bot.templates.ticket_no_access'), conversations_size: @ticket.notes.size})
        expect(open_conversation_form).to eq(expected_template)
      end
    end

    context 'when user does not have privilege to view/add private note' do
      it 'opens the conversation without the private note added for that' do
        group1 = create_group(@account, { name: "Test Group1" } )
        group2 = create_group(@account, { name: "Test Group2" } )
        restricted_role = create_role({ name: "restricted_role }",
                                        privilege_list: %w(manage_tickets reply_ticket)})
        group_role_arr = [{ role_id: restricted_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: group1.id }]
        agent1 = add_agent(@account, {user_roles_attributes: group_role_arr, group_id: group1.id })
        agent2 = add_test_agent(@account, {group_id: group2.id})
        agent1.make_current
        ticket = create_ticket({ requester_id: agent1.id }, group2)
        create_note({source: 0, ticket_id: ticket.id, user_id: agent2.id, private: true, body: 'private comment'})
        open_conversation_form = ServiceBot::ExperienceHandler::Msteams::Conversations::OpenConversationForm.new(params: open_conversation_form_params({ticket_id: ticket.display_id})).call
        expected_template = expected_payload(params: { payload_type: :no_conversations_form_when_private_note_access_not_present, ticket: ticket}, width: "medium")
        expect(open_conversation_form).to eq(expected_template)
      end
    end

    context 'when reply to ticket button is accessed in group scope' do
      it 'opens the conversation form' do
        note1 = create_note({source: 2, ticket_id: @ticket.id, user_id: @agent.id, body: 'note 1'})
        note2 = create_note({source: 2, ticket_id: @ticket.id, user_id: @agent.id, body: 'note 2'})
        note3 = create_note({source: 2, ticket_id: @ticket.id, user_id: @agent.id, body: 'note 3'})
        open_conversation_form = ServiceBot::ExperienceHandler::Msteams::Conversations::OpenConversationForm.new(params: open_conversation_form_params({ticket_id: @ticket.display_id, action_id: 'FS_SERVICE_BOT_MSTEAMS_OPEN_CONVERSATION_FORM_IN_GROUP', group_id: 123})).call
        expected_template = expected_payload(params: { payload_type: :open_conversation_form_group, ticket: @ticket, conversations_size: Helpdesk::Ticket.find(@ticket.id).notes.size, note1: note1, note2: note2, note3: note3, name: @agent.name}, width: "medium")
        expect(open_conversation_form).to eq(expected_template)
      end
    end
  end
end

# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Requests::ActionHandler::OpenTicketForm do
  def open_ticket_form_params
    {
      'trace_id': '28a3fc04-a2a4-4a83-a0a2-3e2102d02783',
      'account_id': @account.id,
      'is_helpful': false,
      'query_text': 'summa issues',
      'task_action': 'open_ticket_form',
      'type': 'task/fetch',
      'teamsPayload': {
        'trace_id': '7eb2f31b-f48a-4015-8cb2-edefa40d0b69',
        'account_id': @account.id,
        'is_helpful': false,
        'query_text': 'summa issues',
        'task_action': 'open_ticket_form',
        'type': 'task/fetch'
      },
      'meta': {
        'emailId': @agent.email
      },
      'emailId': @agent.email,
      'event': 'TASKS'
    }.with_indifferent_access
  end

  def open_ticket_form_message_extension_params
    {
      'teamsPayload': {
        'query_text': 'printer issues'
      },
      'meta': {
        'emailId': @agent.email,
        'accountId': @account.id,
        'message_owner_emailId': @agent.email
      },
      'event': 'MESSAGE_EXTENSIONS',
      'commandId': 'open_ticket_form',
    }.with_indifferent_access
  end

  describe '#call' do
    context 'when the event is a message extension input' do
      it 'opens the ticket form' do
        # stub
        allow_any_instance_of(Account).to receive(:complex_incident_form?).and_return(true)
        # stub

        @account.main_portal_from_cache.make_current
        @agent.make_current
        open_ticket_form = ServiceBot::Requests::ActionHandler::OpenTicketForm.new(params: open_ticket_form_message_extension_params).call
        expect(open_ticket_form.keys).to match_array(%w(taskType type meta template values))
        expect(open_ticket_form['template']).to eq(ServiceBot::Template.new(template: :raise_incident_in_portal).call)
      end
    end
    context 'when ticket form is simple' do
      it 'opens form in msteam' do
        # stub
        allow_any_instance_of(Account).to receive(:complex_incident_form?).and_return(false)
        # stub

        @account.main_portal_from_cache.make_current
        @agent.make_current
        open_ticket_form = ServiceBot::Requests::ActionHandler::OpenTicketForm.new(params: open_ticket_form_params).call
        expect(open_ticket_form.keys).to match_array(%w(taskType type meta template values))
        expect(open_ticket_form['template']).to eq(ServiceBot::Template.new(template: :incident_form).call)
      end
    end
    context 'when ticket form is complex' do
      it 'opens asks user to open form in portal' do
        # stub
        allow_any_instance_of(Account).to receive(:complex_incident_form?).and_return(true)
        # stub

        @account.main_portal_from_cache.make_current
        @agent.make_current
        open_ticket_form = ServiceBot::Requests::ActionHandler::OpenTicketForm.new(params: open_ticket_form_params).call
        expect(open_ticket_form.keys).to match_array(%w(taskType type meta template values))
        expect(open_ticket_form['template']).to eq(ServiceBot::Template.new(template: :raise_incident_in_portal).call)
        expect(open_ticket_form['values']['translations'].keys).to match_array(%w(raise_a_ticket raise_incident_in_portal))
        expect(open_ticket_form['values']['meta'].keys).to match_array(%w(back new_ticket_url workspace_id workspace_label workspace_name description))
      end
    end
  end
end

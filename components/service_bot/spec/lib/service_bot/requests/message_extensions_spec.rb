# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Requests::MessageExtensions do
  def open_ticket_form_params
    {
      'teamsPayload': {
          'query_text': 'summa issues'
      },
      'meta': {
          'account_id': @account.id,
          'emailId': @agent.email,
          'message_owner_emailId': @agent.email
      },
      'event': 'MESSAGE_EXTENSIONS',
      'commandId': 'open_ticket_form'
    }.with_indifferent_access
  end

  def ticket_submitted_params
    {
      'teamsPayload': {
          'task_action': 'raise_incident',
          'account_id': @account.id,
          'requester': @agent.email,
          'subject': 'I have printer issues',
          'description': 'test',
          'status': '2',
          'priority': '1',
          'query_text': 'I have printer issues'
      },
      'meta': {
          'emailId': @agent.email,
          'message_owner_emailId': @agent.email
      },
      'event': 'MESSAGE_EXTENSIONS',
      'commandId': 'raise_incident'
    }.with_indifferent_access
  end

  describe '#process_req' do
    context 'when commandId is open_ticket_form' do
      it 'calls ServiceBot::Requests::ActionHandler::OpenTicketForm' do
        # stub
        allow_any_instance_of(ServiceBot::Requests::ActionHandler::OpenTicketForm).to receive(:call).and_return('success')
        # stub
        @account.make_current
        @agent.make_current
        @account.main_portal_from_cache.make_current
        expect(ServiceBot::Requests::MessageExtensions.new(open_ticket_form_params).process_req).to eq('success')
      end
    end

    context 'when commandId is raise_incident' do
      it 'calls ServiceBot::Requests::ActionHandler::RaiseIncident' do
        # stub
        allow_any_instance_of(ServiceBot::Requests::ActionHandler::RaiseIncident).to receive(:call).and_return('success')
        # stub
        @account.make_current
        @agent.make_current
        @account.main_portal_from_cache.make_current
        expect(ServiceBot::Requests::MessageExtensions.new(ticket_submitted_params).process_req).to eq('success')
      end
    end
  end
end

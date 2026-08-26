# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Requests::ActionHandler::RaiseIncident do

  def params
    {
      'teamsPayload': {
        'task_action': 'raise_incident',
        'ask_feedback': true,
        'account_id': @account.id,
        'requester': 'sample1@freshservice.com',
        'subject': 'I have printer issues',
        'description': 'test',
        'status': '2',
        'priority': '1',
        'query_text': 'I have printer issues'
      },
      'meta': {
        'emailId': @agent.email,
        'message_owner_emailId': 'sample1@freshservice.com',
        'accountId': @account.id
      },
      'event': 'MESSAGE_EXTENSIONS',
      'commandId': 'open_ticket_form',
      'task_type': 'composeExtension'
    }.with_indifferent_access
  end

  def params_with_invalid_requester_email
    {
      'teamsPayload': {
        'task_action': 'raise_incident',
        'account_id': @account.id,
        'requester': '1234', # invalid requester Email id
        'subject': 'I have printer issues',
        'description': 'test',
        'status': '2',
        'priority': '1',
        'query_text': 'I have printer issues'
      },
      'meta': {
        'emailId': @agent.email,
        'message_owner_emailId': '1234',
        'accountId': @account.id
      },
      'event': 'MESSAGE_EXTENSIONS',
      'commandId': 'open_ticket_form',
      'task_type': 'composeExtension'
    }.with_indifferent_access
  end

  describe '#call' do
    context 'when pre validation succeeds' do
      context 'when ticket create is successful' do
        context 'when the logged in user has access to the created ticket' do
          it 'returns the ticket card' do
            # stub
            allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:valid?).and_return(true)
            allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:user_can_access_ticket?).and_return(true)
            allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:incident_ticket).and_return(@account.tickets.incidents.first)
            # stub

            @account.main_portal_from_cache.make_current
            @agent.make_current
            allow_any_instance_of(ServiceBot::Requests::ActionHandler::RaiseIncident).to receive(:v2_account?).and_return(false)
            raise_incident = ServiceBot::Requests::ActionHandler::RaiseIncident.new(params: params).call
            expect(raise_incident.keys).to match_array(%w(taskType type meta template values))
            expect(raise_incident['template']).to eq(ServiceBot::Template.new(template: :ticket_card).call)
          end
        end

        context 'when the logged in user has access to the created ticket' do
          it 'returns the ticket card' do
            # stub
            allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:valid?).and_return(true)
            allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:user_can_access_ticket?).and_return(true)
            allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:incident_ticket).and_return(@account.tickets.incidents.first)
            # stub

            @account.main_portal_from_cache.make_current
            @agent.make_current
            allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(true)

            raise_incident = ServiceBot::Requests::ActionHandler::RaiseIncident.new(params: params).call

            expect(raise_incident.keys).to match_array(%w(taskType type meta template values))
            expect(raise_incident['template']).to eq(ServiceBot::Template.new(template: :default_card).call)
          end
        end

        context 'when the logged in user have v2 access to the created ticket' do
          it 'returns the restricted default_card card' do
            # stub
            allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:valid?).and_return(true)
            allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:user_can_access_ticket?).and_return(false)
            allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:incident_ticket).and_return(@account.tickets.incidents.first)
            allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(false)
            # stub
            @account.main_portal_from_cache.make_current
            @agent.make_current
            raise_incident = ServiceBot::Requests::ActionHandler::RaiseIncident.new(params: params).call
            expect(raise_incident.keys).to match_array(%w(taskType type meta template values))
            expect(raise_incident['template']).to eq(ServiceBot::Template.new(template: :restricted_ticket_card).call)
          end
        end
        it 'asks for feedback' do
          # stub
          allow_any_instance_of(ServiceBot::Requests::ActionHandler::RaiseIncident).to receive(:v2_account?).and_return(false)
          allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:valid?).and_return(true)
          allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:user_can_access_ticket?).and_return(true)
          allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:incident_ticket).and_return(@account.tickets.incidents.first)
          # stub
          @account.main_portal_from_cache.make_current
          @agent.make_current
          Sidekiq::Testing.fake! do
            ServiceBot::PostAsyncMessageWorker.jobs.clear
            ServiceBot::Requests::ActionHandler::RaiseIncident.new(params: params).call
            expect(ServiceBot::PostAsyncMessageWorker.jobs.size).to eq(1)
          end
        end
      end
      context 'when ticket create fails' do
        it 'returns ticket create failed response' do
          # stub
          allow_any_instance_of(ServiceBot::Requests::ActionHandler::RaiseIncident).to receive(:v2_account?).and_return(false)
          allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:valid?).and_return(true)
          # stub

          @account.main_portal_from_cache.make_current
          @agent.make_current
          raise_incident = ServiceBot::Requests::ActionHandler::RaiseIncident.new(params: params_with_invalid_requester_email).call
          expect(raise_incident.keys).to match_array(%w(taskType type meta template values))
          expect(raise_incident['values']['message']).to eq(I18n.t('answer_bot.ticket_create_failed'))
        end
      end
    end

    context 'when pre validation fails' do
      it 'return validation error response' do
        @account.main_portal_from_cache.make_current
        @agent.make_current
        allow_any_instance_of(ServiceBot::Requests::ActionHandler::RaiseIncident).to receive(:v2_account?).and_return(false)
        raise_incident = ServiceBot::Requests::ActionHandler::RaiseIncident.new(params: params_with_invalid_requester_email).call
        expect(raise_incident.keys).to match_array(%w(taskType type meta template values))
        expect(raise_incident['template']).to eq(ServiceBot::Template.new(template: :incident_form).call)
      end
    end

    context 'When va_summarize_enabled and conversational_support_in_slack_channel is enabled' do
      before do
        allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      end
      it 'posts conversational simple text message' do
        allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:valid?).and_return(true)
        allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:user_can_access_ticket?).and_return(true)
        allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:incident_ticket).and_return(@account.tickets.incidents.first)
        @account.main_portal_from_cache.make_current
        @agent.make_current
        allow_any_instance_of(ServiceBot::Requests::ActionHandler::RaiseIncident).to receive(:v2_account?).and_return(false)
        raise_incident = ServiceBot::Requests::ActionHandler::RaiseIncident.new(params: params)
        expect(raise_incident.send(:construct_v1_ticket_response)).to eq(:simple_message_text)
      end

      context 'teams is v2' do
        it 'posts conversational simple text message' do
          allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:valid?).and_return(true)
          expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('PostMessage', call: 'success'))
          allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:user_can_access_ticket?).and_return(true)
          allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:incident_ticket).and_return(@account.tickets.incidents.first)
          @account.main_portal_from_cache.make_current
          @agent.make_current
          allow_any_instance_of(ServiceBot::Requests::ActionHandler::RaiseIncident).to receive(:v2_account?).and_return(true)
          raise_incident = ServiceBot::Requests::ActionHandler::RaiseIncident.new(params: params)
          raise_incident.call
        end
      end
    end

    context 'When va_summarize is enabled and conversational_support_in_slack_channel is disabled' do
      before do
        allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(false)
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      end
      it 'posts ticket card' do
        allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:valid?).and_return(true)
        allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:user_can_access_ticket?).and_return(true)
        allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:incident_ticket).and_return(@account.tickets.incidents.first)
        @account.main_portal_from_cache.make_current
        @agent.make_current
        allow_any_instance_of(ServiceBot::Requests::ActionHandler::RaiseIncident).to receive(:v2_account?).and_return(false)
        raise_incident = ServiceBot::Requests::ActionHandler::RaiseIncident.new(params: params)
        expect(raise_incident.send(:construct_v1_ticket_response)).to eq(:ticket_card)
      end
    end
  end
end

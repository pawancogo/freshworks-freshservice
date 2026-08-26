# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Services::FreddyTrace::ClickRaiseTicket do
  def raise_ticket_params
    {
      'trace_id': '28a3fc04-a2a4-4a83-a0a2-3e2102d02783',
      'account_id': 1,
      'is_helpful': false,
      'query_text': 'summa issues',
      'task_action': 'construct_incident_info',
      'type': 'task/fetch',
      'teamsPayload': {
        'trace_id': '7eb2f31b-f48a-4015-8cb2-edefa40d0b69',
        'account_id': @account.id,
        'is_helpful': false,
        'query_text': 'summa issues',
        'task_action': 'construct_incident_info',
        'type': 'task/fetch'
      },
      'meta': {
        'emailId': @agent.email
      },
      'emailId': @agent.email,
      'event': 'TASKS'
    }
  end

  describe '#call' do
    it 'calls ServiceBot::Freddy::Feedback' do
      # stub
      allow_any_instance_of(ServiceBot::Freddy::Feedback).to receive(:call).and_return('success')
      # stub
      raise_ticket = ServiceBot::Services::FreddyTrace::ClickRaiseTicket.new(params: raise_ticket_params)
      expect(raise_ticket.call).to eq('success')
    end
  end
end

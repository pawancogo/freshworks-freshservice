# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::ExperienceHandler::Msteams::AgentShowAssignedTickets do
  before { @agent.make_current }
  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  def params(status)
    {

      'event': 'INTERACTION',
      'app_users': [
        {
          'profile': {
            'profile_unique_id': User.current.email,
            'external_user_id"': 'd220e5d4-f0fd-4ad6-92f7-628c59b4c57d'
          },
          'user_id': '7839866231327305849'
        }
      ],
      "client": {
        'account_id': Account.current.id,
        'channel_id': '7839866231326603920',
        'organisation_id': '460350611790661229'
      },
      'channel_type': 'MS_TEAMS',
      'action_block': {
        'payload_type': 'submit',
        'scope': 'personal',
        'action_id': 'message',
        'payload': {
          'value': {
            'action_id': 'FS_SERVICE_BOT_MSTEAMS_AGENT_SHOW_ASSIGNED_TICKETS_IN_DM',
            'status': status
          }
        }
      },
      'version': 'channel',
      'id': 'msteams'
    }
  end

  describe '#call' do
    context 'when status is resolved' do
      it 'calls ShowAssignedTickets handler with scope as resolved_and_closed_tickets and status as resolved' do
        expect_any_instance_of(ServiceBot::Msteams::ShowAssignedTickets).to receive(:call).once
        ServiceBot::ExperienceHandler::Msteams::AgentShowAssignedTickets.new(params: params('resolved')).call
      end
    end

    context 'when status is open' do
      it 'calls ShowAssignedTickets handler with scope as unresolved and status as open' do
        expect_any_instance_of(ServiceBot::Msteams::ShowAssignedTickets).to receive(:call).once
        ServiceBot::ExperienceHandler::Msteams::AgentShowAssignedTickets.new(params: params('open')).call
      end
    end
  end
end

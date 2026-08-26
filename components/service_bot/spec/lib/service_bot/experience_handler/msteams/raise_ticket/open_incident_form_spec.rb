# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::ExperienceHandler::Msteams::RaiseTicket::OpenIncidentForm, type: :unit do
  let(:studio?) { true }
  let(:account) do
    instance_double(Account, id: 1, chat_ai_agent_studio_enabled?: studio?, complex_incident_form?: false)
  end
  let(:payload_hash) do
    {
      'trace_id' => 'tr-1',
      'is_helpful' => true,
      'conversation_id' => 'conv-1',
      'action_id' => 'FS_SERVICE_BOT_MSTEAMS_CREATE_ADMISSIONS_TICKET'
    }
  end
  let(:params) do
    {
      action_block: {
        payload: {
          channel: { channelUniqueId: 'tenant-xyz' }
        }
      }
    }.with_indifferent_access
  end

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(User).to receive(:current).and_return(instance_double(User, id: 1))
    allow_any_instance_of(described_class).to receive(:set_current_workspace)
    allow_any_instance_of(described_class).to receive(:payload).and_return(payload_hash)
    allow(ServiceBot::ExperienceHandler::Msteams::RaiseTicket::RaiseTicketInTeams).to receive(:new)
      .with(params: params)
      .and_return(instance_double(ServiceBot::ExperienceHandler::Msteams::RaiseTicket::RaiseTicketInTeams, call: :ok))
    allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?).and_return(true)
  end

  it 'skips conv_summary_from_freddy and send_freddy_feedback when Agent Studio is enabled' do
    allow_any_instance_of(described_class).to receive(:chat_ai_agent_deployed_in_account_level?).and_return(true)

    expect(ServiceBot::Freddy::ConvSummary).not_to receive(:new)
    expect(ServiceBot::Freddy::Feedback).not_to receive(:new)

    described_class.new(params: params).call
  end

  context 'when Agent Studio is disabled' do
    let(:studio?) { false }

    it 'runs ConvSummary and Feedback before raise_incident_in_teams' do
      expect(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(instance_double(ServiceBot::Freddy::ConvSummary, call: true))
      expect(ServiceBot::Freddy::Feedback).to receive(:new).and_return(instance_double(ServiceBot::Freddy::Feedback, call: true))

      described_class.new(params: params).call
    end
  end
end

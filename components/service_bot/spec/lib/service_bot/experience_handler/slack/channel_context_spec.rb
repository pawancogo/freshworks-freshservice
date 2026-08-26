# frozen_string_literal: true
require 'rails_helper'

RSpec.describe ServiceBot::ExperienceHandler::Slack::ChannelContext, type: :unit do
  let(:dummy_class) do
    Class.new do
      include ServiceBot::ExperienceHandler::Slack::ChannelContext
      attr_accessor :params
    end
  end

  subject(:context) { dummy_class.new }

  # This is the structure the current code expects — matches real Slack button click payload
  let(:valid_action_value) do
    {
      channel_type: 'slack',
      group_id: '7839866231326857473',
      parent_thread_id: '1763641400.366589',
      trace_id: '2d694121-c094-4987-9916-359b70827512',
      conversation_id: '1127a6c8-2d50-4fe2-9778-2cbf5771cb38',
      query_text: 'facing vpn issue'
    }.to_json
  end

  let(:base_params) do
    {
      "action_block" => {
        "payload" => {
          "actions" => [
            {
              "value" => valid_action_value
            }
          ]
        }
      },
      "app_users" => [
        {
          "profile" => {
            "profile_unique_id" => "murlidhartest@gmail.com"
          }
        }
      ],
      client: { channel_unique_id: "T09CC1F5SDN" }
    }.with_indifferent_access
  end

  before do
    context.params = base_params
    allow(Account).to receive(:current).and_return(double(mee_agent_live_handover?: false))
  end

  describe '#get_video_call_link' do
    context 'when mee_agent_live_handover is disabled' do
      it 'returns nil' do
        expect(context.get_video_call_link).to be_nil
      end
    end

    context 'when mee_agent_live_handover is enabled' do
      before do
        allow(Account).to receive(:current).and_return(double(mee_agent_live_handover?: true))
        allow(Config).to receive(:agent_handover_links)
          .and_return(double(config: { SLACK: { agent_live_link: 'https://zoom.example.com/123' } }))
      end

      it 'returns the agent_live_link for the slack channel' do
        expect(context.get_video_call_link).to eq('https://zoom.example.com/123')
      end
    end

    context 'when mee_agent_live_handover is enabled but Config.agent_handover_links returns nil' do
      before do
        allow(Account).to receive(:current).and_return(double(mee_agent_live_handover?: true))
        allow(Config).to receive(:agent_handover_links).and_return(nil)
      end

      it 'returns nil and executes the || {} fallback' do
        expect(context.get_video_call_link).to be_nil
      end
    end
  end

  describe '#get_video_link_text' do
    context 'when mee_agent_live_handover is disabled' do
      it 'returns nil' do
        expect(context.get_video_link_text).to be_nil
      end
    end

    context 'when mee_agent_live_handover is enabled' do
      before do
        allow(Account).to receive(:current).and_return(double(mee_agent_live_handover?: true))
        allow(Config).to receive(:agent_handover_links)
          .and_return(double(config: { SLACK: { video_link_text: 'Join Zoom' } }))
      end

      it 'returns the video_link_text for the slack channel' do
        expect(context.get_video_link_text).to eq('Join Zoom')
      end
    end

    context 'when mee_agent_live_handover is enabled but Config.agent_handover_links returns nil' do
      before do
        allow(Account).to receive(:current).and_return(double(mee_agent_live_handover?: true))
        allow(Config).to receive(:agent_handover_links).and_return(nil)
      end

      it 'returns nil and executes the || {} fallback' do
        expect(context.get_video_link_text).to be_nil
      end
    end
  end
end

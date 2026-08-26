# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Msteams::SimpleMessageIntent::Dm, type: :unit do
  let(:channel_ctx) do
    {
      channel_type: 'MS_TEAMS',
      user_email: 'u@example.com',
      channel_unique_id: 'tenant-1'
    }
  end

  let(:params) do
    {
      intent_params: {
        messages: [{ message_content: { content: 'Hello from VA' } }]
      },
      metadata: { channel_context: channel_ctx }
    }.with_indifferent_access
  end

  let(:teams_dm) { { is_markdown: true, body: { 'MS_TEAMS' => {} }, realm: 'ms_teams' } }
  let(:account) { instance_double(Account, id: 1) }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:mee_msteams_streaming?).and_return(false)
    allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(
      instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_dm_payload: teams_dm)
    )
  end

  describe '#call' do
    it 'uses TeamsHooks with view_id when metadata reply_to_id is present (lines 11–12)' do
      reply_params = params.deep_dup
      reply_params[:metadata][:channel_context] = channel_ctx.merge(reply_to_id: 'adaptive-view-9')

      hooks = instance_double(ServiceBot::Actions::TeamsHooks, call: true)
      expect(ServiceBot::Actions::TeamsHooks).to receive(:new).with(
        payload: teams_dm.merge(view_id: 'adaptive-view-9')
      ).and_return(hooks)
      expect(ServiceBot::Actions::PostMessage).not_to receive(:new)

      described_class.new(params: reply_params).call
    end

    it 'posts via PostMessage when reply_to_id is absent (line 14)' do
      post = instance_double(ServiceBot::Actions::PostMessage, call: true)
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: teams_dm).and_return(post)
      expect(ServiceBot::Actions::TeamsHooks).not_to receive(:new)

      described_class.new(params: params).call
    end

    it 'treats reply_to_id as blank when metadata omits channel_context (safe-nav else on line 21)' do
      sparse = params.deep_dup
      sparse[:metadata] = {}

      post = instance_double(ServiceBot::Actions::PostMessage, call: true)
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: teams_dm).and_return(post)
      expect(ServiceBot::Actions::TeamsHooks).not_to receive(:new)

      described_class.new(params: sparse).call
    end

    it 'uses dm_or_streaming_payload when streaming is enabled and reply_to_id is blank' do
      allow(account).to receive(:mee_msteams_streaming?).and_return(true)
      allow(BaseRedis).to receive(:get_key).and_return('stream-entity-1')
      allow(BaseRedis).to receive(:remove_key)

      handler = described_class.new(params: params)
      stream_payload = { stream: 1 }
      expect(handler).to receive(:dm_or_streaming_payload).with(
        hash_including(template: :simple_message_msteams)
      ).and_return(stream_payload)

      post = instance_double(ServiceBot::Actions::PostMessage, call: true)
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: stream_payload).and_return(post)

      handler.call
    end
  end
end

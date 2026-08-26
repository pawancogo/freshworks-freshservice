# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Msteams::SimpleMessageIntent::Dm, type: :unit do
  before do
    allow(Account).to receive(:current).and_return(
      instance_double(Account, id: 1, mee_msteams_copilot_dm?: false)
    )
    allow(User).to receive(:current).and_return(instance_double(User, id: 1))
  end

  let(:params) do
    {
      intent_params: {
        messages: [
          { message_content: { content: '<p>Hello</p>' } }
        ]
      },
      metadata: {
        channel_context: {
          channel_type: 'ms_teams',
          scope: 'DM',
          user_email: 'user@example.com',
          channel_unique_id: 'tenant-1',
          fs_request_id: 'fs-req-1'
        }
      }
    }.with_indifferent_access
  end

  describe '#reply_to_id' do
    it 'returns reply_to_id from metadata channel_context' do
      p = params.deep_merge(metadata: { channel_context: { reply_to_id: 'view-from-meta' } })
      expect(described_class.new(params: p).send(:reply_to_id)).to eq('view-from-meta')
    end

    it 'returns nil when reply_to_id is absent' do
      expect(described_class.new(params: params).send(:reply_to_id)).to be_nil
    end

    it 'returns nil when metadata channel_context is blank (safe navigation)' do
      p = params.deep_dup.tap { |x| x[:metadata] = {} }
      expect(described_class.new(params: p).send(:reply_to_id)).to be_nil
    end

    it 'normalizes blank reply_to_id to nil via presence' do
      p = params.deep_merge(metadata: { channel_context: { reply_to_id: '' } })
      expect(described_class.new(params: p).send(:reply_to_id)).to be_nil
    end
  end

  describe '#initialize' do
    it 'keeps channel context under metadata (channel_context helper reads metadata)' do
      raw = {
        intent_params: params[:intent_params],
        metadata: params[:metadata]
      }.with_indifferent_access

      inst = described_class.new(params: raw)
      expect(inst.send(:metadata_channel_context)[:fs_request_id]).to eq('fs-req-1')
    end
  end

  describe '#call' do
    it 'uses teams_streaming_payload when MS Teams streaming is on and a stream entity id exists' do
      allow(Account.current).to receive(:mee_msteams_streaming?).and_return(true)
      allow(BaseRedis).to receive(:get_key).and_return('stream-entity-1')
      allow(BaseRedis).to receive(:remove_key)

      captured = nil
      expect(ServiceBot::Actions::PostMessage).to receive(:new) do |args|
        captured = args[:payload].with_indifferent_access
        double(call: true)
      end

      described_class.new(params: params).call

      expect(captured[:reference_id]).to eq('fs-req-1')
      expect(captured.dig(:body, 'MS_TEAMS', :entity_type)).to eq('STREAM_ENTITY')
    end

    it 'uses teams_dm_payload when streaming is off' do
      allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)

      captured = nil
      expect(ServiceBot::Actions::PostMessage).to receive(:new) do |args|
        captured = args[:payload].with_indifferent_access
        double(call: true)
      end

      described_class.new(params: params).call

      expect(captured[:reference_id]).to be_nil
      expect(captured.dig(:body, 'MS_TEAMS', :entity_type)).to be_nil
    end

    context 'when reply_to_id is present' do
      let(:reply_view_id) { 'adaptive-card-view-dm-1' }
      let(:teams_dm_payload) { { is_markdown: true, body: { 'MS_TEAMS' => {} }, realm: 'ms_teams', act_as: 'bot' } }

      let(:params) do
        super().deep_merge(metadata: { channel_context: { reply_to_id: reply_view_id } })
      end

      before do
        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(
          instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_dm_payload: teams_dm_payload)
        )
      end

      it 'invokes TeamsHooks with DM payload merged with view_id' do
        hooks = instance_double(ServiceBot::Actions::TeamsHooks, call: true)
        merged = teams_dm_payload.merge(view_id: reply_view_id)
        expect(ServiceBot::Actions::TeamsHooks).to receive(:new).with(payload: merged).and_return(hooks)
        expect(ServiceBot::Actions::PostMessage).not_to receive(:new)

        described_class.new(params: params).call
      end
    end
  end
end

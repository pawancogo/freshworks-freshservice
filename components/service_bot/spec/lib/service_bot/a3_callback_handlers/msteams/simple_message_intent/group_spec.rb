# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Msteams::SimpleMessageIntent::Group, type: :unit do
  let(:channel_ctx) do
    {
      channel_type: 'MS_TEAMS',
      group_id: '7839866231326866078',
      channel_thread_id: '1777509512235',
      channel_unique_id: 'tenant-uuid'
    }
  end

  let(:params) do
    {
      intent_params: {
        messages: [{ message_content: { content: "I'm glad to hear that I could assist you!!!" } }]
      },
      metadata: { channel_context: channel_ctx }
    }.with_indifferent_access
  end

  let(:teams_payload) { { is_markdown: true, body: { 'MS_TEAMS' => {} }, realm: 'ms_teams', group_id: 'g', act_as: 'bot' } }

  before do
    allow(Account).to receive(:current).and_return(instance_double(Account, id: 1))
    allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(
      instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_channel_payload: teams_payload)
    )
  end

  describe '#reply_to_id' do
    it 'returns reply_to_id from metadata channel_context' do
      ctx = channel_ctx.merge(reply_to_id: 'group-view-1')
      p = params.deep_dup.tap { |x| x[:metadata][:channel_context] = ctx }
      expect(described_class.new(params: p).send(:reply_to_id)).to eq('group-view-1')
    end

    it 'returns nil when reply_to_id is absent' do
      expect(described_class.new(params: params).send(:reply_to_id)).to be_nil
    end

    it 'returns nil when metadata channel_context is blank (safe navigation)' do
      p = params.deep_dup.tap { |x| x[:metadata] = {} }
      expect(described_class.new(params: p).send(:reply_to_id)).to be_nil
    end

    it 'normalizes blank reply_to_id to nil via presence' do
      ctx = channel_ctx.merge(reply_to_id: '')
      p = params.deep_dup.tap { |x| x[:metadata][:channel_context] = ctx }
      expect(described_class.new(params: p).send(:reply_to_id)).to be_nil
    end
  end

  describe '#call' do
    context 'when reply_to_id is blank' do
      it 'posts via PostMessage' do
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: teams_payload).and_return(double(call: true))
        expect(ServiceBot::Actions::TeamsHooks).not_to receive(:new)

        described_class.new(params: params).call
      end
    end

    context 'when reply_to_id is present' do
      let(:channel_ctx) do
        super().merge(reply_to_id: 'adaptive-card-view-1')
      end

      it 'invokes TeamsHooks with channel payload merged with view_id' do
        merged = teams_payload.merge(view_id: 'adaptive-card-view-1')
        hooks = instance_double(ServiceBot::Actions::TeamsHooks, call: true)
        expect(ServiceBot::Actions::TeamsHooks).to receive(:new).with(payload: merged).and_return(hooks)
        expect(ServiceBot::Actions::PostMessage).not_to receive(:new)

        described_class.new(params: params).call
      end
    end

    it 'uses TeamsHooks with view_id when metadata reply_to_id is present (lines 9-10)' do
      reply_params = params.deep_dup
      reply_params[:metadata][:channel_context] = channel_ctx.merge(reply_to_id: 'card-root-42')

      hooks = instance_double(ServiceBot::Actions::TeamsHooks, call: true)
      expect(ServiceBot::Actions::TeamsHooks).to receive(:new).with(
        payload: teams_payload.merge(view_id: 'card-root-42')
      ).and_return(hooks)
      expect(ServiceBot::Actions::PostMessage).not_to receive(:new)

      described_class.new(params: reply_params).call
    end

    it 'treats reply_to_id as blank when metadata omits channel_context (safe-nav else on line 19)' do
      sparse = params.deep_dup
      sparse[:metadata] = {}

      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: teams_payload).and_return(double(call: true))
      expect(ServiceBot::Actions::TeamsHooks).not_to receive(:new)

      described_class.new(params: sparse).call
    end
  end
end

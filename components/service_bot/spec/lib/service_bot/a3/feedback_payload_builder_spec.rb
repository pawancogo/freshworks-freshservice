# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3::FeedbackPayloadBuilder, type: :unit do
  let(:account) { double('Account', id: 100, full_domain: 'test.freshservice.com') }
  let(:current_user) { double('User', id: 1, email: 'test@example.com', time_zone: 'UTC') }
  let(:portal) { double('Portal', id: 1) }
  let(:conversation_id) { '3bba5d96-fa28-4158-a63f-9157b7b246d1' }
  let(:trace_id) { 'aghsfgdhgg3bba5d96-fa28-4158-a63f-9157b7b' }
  let(:request_id) { '6ce660c1-f92c-4662-b349-98b913829f24' }

  before do
    Thread.current[:portal] = portal
    allow(Account).to receive(:current).and_return(account)
    allow(User).to receive(:current).and_return(current_user)
    allow(account).to receive(:main_portal_from_cache).and_return(portal)
  end

  after do
    Thread.current[:portal] = nil
  end

  def params(action_id, channel_type: 'support_portal', context: {})
    {
      channel_type: channel_type,
      action_id: action_id,
      metadata: {
        conversation_id: conversation_id,
        trace_id: trace_id,
        request_id: request_id
      },
      context: context
    }.with_indifferent_access
  end

  describe '#build' do
    shared_examples 'HELPFUL feedback' do |action_id, channel_type|
      let(:result) { described_class.new(params: params(action_id, channel_type: channel_type)).build }

      it 'sets feedback_type to HELPFUL' do
        expect(result[:feedback_type]).to eq('HELPFUL')
      end

      it 'sets product_ticket_id from conversation_id' do
        expect(result[:product_ticket_id]).to eq(conversation_id)
      end
    end

    shared_examples 'UNHELPFUL feedback' do |action_id, channel_type|
      let(:result) { described_class.new(params: params(action_id, channel_type: channel_type)).build }

      it 'sets feedback_type to UNHELPFUL' do
        expect(result[:feedback_type]).to eq('UNHELPFUL')
      end
    end

    context 'support portal' do
      it_behaves_like 'HELPFUL feedback', 'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_SUPPORT_PORTAL_YES', 'support_portal'
      it_behaves_like 'UNHELPFUL feedback', 'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_SUPPORT_PORTAL_NO', 'support_portal'
    end

    context 'slack DM' do
      it_behaves_like 'HELPFUL feedback', 'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES', 'SLACK'
      it_behaves_like 'UNHELPFUL feedback', 'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO', 'SLACK'
    end

    context 'slack group' do
      it_behaves_like 'HELPFUL feedback', 'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES', 'SLACK'
      it_behaves_like 'UNHELPFUL feedback', 'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_NO', 'SLACK'
    end

    context 'when channel_type is only nested under context (e.g. Slack block_actions button value)' do
      subject(:result) do
        described_class.new(params: {
          action_id: 'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_NO',
          conversation_id: conversation_id,
          data: {},
          context: { channel_type: 'SLACK' }
        }.with_indifferent_access).build
      end

      it 'resolves feedback_type from nested channel_type' do
        expect(result[:feedback_type]).to eq('UNHELPFUL')
      end
    end

    context 'msteams DM' do
      it_behaves_like 'HELPFUL feedback', 'FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES', 'MS_TEAMS'
      it_behaves_like 'UNHELPFUL feedback', 'FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO', 'MS_TEAMS'
    end

    context 'msteams group' do
      it_behaves_like 'HELPFUL feedback', 'FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES', 'MS_TEAMS'
      it_behaves_like 'UNHELPFUL feedback', 'FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_NO', 'MS_TEAMS'
    end

    context 'reply_to_id in channel_context' do
      let(:base) do
        params('FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_SUPPORT_PORTAL_YES')
      end

      it 'includes non-blank top-level reply_to_id' do
        result = described_class.new(params: base.merge(reply_to_id: 'adaptive-view-9')).build

        expect(result[:channel_context][:reply_to_id]).to eq('adaptive-view-9')
      end

      it 'sets reply_to_id to nil when top-level reply_to_id is absent' do
        result = described_class.new(params: base).build

        expect(result[:channel_context]).to have_key(:reply_to_id)
        expect(result[:channel_context][:reply_to_id]).to be_nil
      end

      it 'normalizes blank top-level reply_to_id to nil via presence' do
        result = described_class.new(params: base.merge(reply_to_id: '')).build

        expect(result[:channel_context][:reply_to_id]).to be_nil
      end
    end

    context 'channel_context' do
      subject(:result) do
        described_class.new(params: params(
          'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_SUPPORT_PORTAL_YES',
          context: { rts_channel: 'rts-channel-123' }
        )).build
      end

      it 'includes dynamic fields' do
        ctx = result[:channel_context]
        expect(ctx[:user_id]).to eq(current_user.id)
        expect(ctx[:portal_id]).to eq(1)
        expect(ctx[:user_email]).to eq(current_user.email)
        expect(ctx[:account_id]).to eq(account.id)
        expect(ctx[:account_domain]).to eq(account.full_domain)
        expect(ctx[:timezone]).to match(/^(\+|-)\d{2}:\d{2}$/)
        expect(ctx[:request_id]).to eq(request_id)
        expect(ctx[:trace_id]).to eq(trace_id)
      end

      it 'merges params context on top (context wins)' do
        expect(result[:channel_context][:rts_channel]).to eq('rts-channel-123')
      end
    end

    context 'when params context overrides defaults' do
      subject(:result) do
        described_class.new(params: params(
          'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_SUPPORT_PORTAL_YES',
          context: { channel_type: 'custom_override' }
        )).build
      end

      it 'uses the context value over the default' do
        expect(result[:channel_context][:channel_type]).to eq('custom_override')
      end
    end

    context 'when metadata fields are nil' do
      subject(:result) do
        described_class.new(params: {
          channel_type: 'support_portal',
          action_id: 'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_SUPPORT_PORTAL_YES',
          metadata: {}
        }.with_indifferent_access).build
      end

      it 'sets product_ticket_id to nil' do
        expect(result[:product_ticket_id]).to be_nil
      end

      it 'leaves trace_id as nil in channel_context when metadata omits it' do
        expect(result[:channel_context]).to have_key(:trace_id)
        expect(result[:channel_context][:trace_id]).to be_nil
      end
    end

    context 'when conversation_id is on payload root (Slack/MS Teams A3 experience, no metadata key)' do
      subject(:result) do
        described_class.new(params: {
          channel_type: 'MS_TEAMS',
          action_id: 'FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES',
          conversation_id: '1777567443962',
          context: { channel_type: 'MS_TEAMS', conversation_id: '1777567443962' },
          data: { ref_ids: ['18617-null'], uuid: '46a83555-bcef-410a-830f-92d0146ce9ee' }
        }.with_indifferent_access).build
      end

      it 'sets product_ticket_id from top-level conversation_id' do
        expect(result[:product_ticket_id]).to eq('1777567443962')
      end

      it 'sets feedback_type' do
        expect(result[:feedback_type]).to eq('HELPFUL')
      end
    end

    context 'when request_id is missing from metadata' do
      subject(:result) do
        described_class.new(params: {
          channel_type: 'support_portal',
          action_id: 'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_SUPPORT_PORTAL_YES',
          metadata: { conversation_id: conversation_id, trace_id: trace_id }
        }.with_indifferent_access).build
      end

      it 'falls back to Thread.current[:message_uuid]' do
        Thread.current[:message_uuid] = 'thread-uuid-123'
        expect(result[:channel_context][:request_id]).to eq('thread-uuid-123')
        Thread.current[:message_uuid] = nil
      end
    end

    context 'when reply_to_id is present (Adaptive Card thread reply)' do
      subject(:result) do
        described_class.new(params: params(
          'FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES',
          channel_type: 'MS_TEAMS'
        ).merge(reply_to_id: 'adaptive-root-77')).build
      end

      it 'includes reply_to_id in channel_context' do
        expect(result[:channel_context][:reply_to_id]).to eq('adaptive-root-77')
      end
    end

    context 'when reply_to_id is blank or absent' do
      subject(:result) do
        described_class.new(params: params(
          'FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES',
          channel_type: 'MS_TEAMS'
        ).merge(reply_to_id: '')).build
      end

      it 'sets reply_to_id to nil in channel_context' do
        expect(result[:channel_context][:reply_to_id]).to be_nil
      end
    end
  end
end

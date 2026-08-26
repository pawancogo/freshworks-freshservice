# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Msteams::FeedbackIntent, type: :unit do
  let(:reply_contents) do
    [
      {
        type: 'button_options',
        data: {
          sections: [
            {
              contents: [
                { payload: { uuid: 'trace-from-quick-reply' } }
              ]
            }
          ]
        }
      }
    ]
  end

  let(:params) do
    {
      product_ticket_id: 'pt-99',
      intent_params: {
        messages: [
          {
            message_content: { content: 'Assistant says hello' },
            reply_contents: reply_contents
          }
        ]
      },
      metadata: {
        channel_context: {
          channel_type: 'ms_teams',
          scope: 'DM',
          markdown_text: 'reset my password',
          conversation_id: 'conv-1',
          channel_unique_id: 'tenant-1',
          user_email: 'user@example.com',
          event_type: 'message_received'
        }
      }
    }.with_indifferent_access
  end

  before do
    allow(Account.current).to receive(:msteams_v2_account?).and_return(true)
  end

  describe '#quick_reply_payload' do
    let(:handler_class) { described_class::V2DmHandler }

    it 'returns the first option payload as an indifferent hash when payload is present' do
      qp = handler_class.new(params: params).send(:quick_reply_payload)
      expect(qp[:uuid]).to eq('trace-from-quick-reply')
      expect(qp['uuid']).to eq('trace-from-quick-reply')
    end

    it 'returns an empty indifferent hash when no button_options block exists' do
      p = params.deep_dup
      p[:intent_params][:messages][0][:reply_contents] = [{ type: 'text', data: {} }]

      expect(handler_class.new(params: p).send(:quick_reply_payload)).to eq({}.with_indifferent_access)
    end

    it 'returns an empty indifferent hash when the first option has no payload' do
      p = params.deep_dup
      p[:intent_params][:messages][0][:reply_contents] = [
        {
          type: 'button_options',
          data: { sections: [{ contents: [{ label: 'Yes' }] }] }
        }
      ]

      expect(handler_class.new(params: p).send(:quick_reply_payload)).to eq({}.with_indifferent_access)
    end

    it 'returns an empty indifferent hash when button_options has no first content row' do
      p = params.deep_dup
      p[:intent_params][:messages][0][:reply_contents] = [
        {
          type: 'button_options',
          data: { sections: [{ contents: [] }] }
        }
      ]

      expect(handler_class.new(params: p).send(:quick_reply_payload)).to eq({}.with_indifferent_access)
    end
  end

  describe '#feedback_template_params' do
    let(:handler_class) { described_class::V2DmHandler }

    it 'builds feedback params from channel context and markdown query' do
      intent = handler_class.new(params: params)
      fp = intent.send(:feedback_template_params)
      expect(fp.slice(:channel_unique_id, :conversation_id, :scope, :query_text)).to eq(
        channel_unique_id: 'tenant-1',
        conversation_id: 'conv-1',
        scope: 'DM',
        query_text: 'reset my password'
      )
      expect(fp[:context].to_h.symbolize_keys).to include(channel_type: 'ms_teams', conversation_id: 'conv-1')
      expect(fp[:data][:uuid]).to eq('trace-from-quick-reply')
    end

    it 'prefers markdown_text over quick_reply_payload user_query when both are present' do
      p = params.deep_dup
      p[:intent_params][:messages][0][:reply_contents][0][:data][:sections][0][:contents][0][:payload][:user_query] = 'from quick reply only'
      intent = handler_class.new(params: p)
      expect(intent.send(:feedback_template_params)[:query_text]).to eq('reset my password')
    end

    it 'uses quick_reply_payload user_query for query_text when markdown_text is absent' do
      p = params.deep_dup
      p[:metadata][:channel_context].delete(:markdown_text)
      p[:intent_params][:messages][0][:reply_contents] = [
        {
          type: 'button_options',
          data: {
            sections: [
              {
                contents: [
                  { payload: { uuid: 'trace-2', user_query: 'How do I reset VPN?' } }
                ]
              }
            ]
          }
        }
      ]
      intent = handler_class.new(params: p)
      expect(intent.send(:feedback_template_params)[:query_text]).to eq('How do I reset VPN?')
    end

    it 'sets query_text to nil when markdown_text is absent and quick_reply has no user_query' do
      p = params.deep_dup
      p[:metadata][:channel_context].delete(:markdown_text)
      intent = handler_class.new(params: p)
      expect(intent.send(:feedback_template_params)[:query_text]).to be_nil
    end

    it 'reads channel_unique_id and channel_type via channel_context#dig for the template hash' do
      p = params.deep_dup
      p[:metadata][:channel_context][:channel_unique_id] = 'tenant-xyz'
      p[:metadata][:channel_context][:channel_type] = 'MS_TEAMS'
      fp = handler_class.new(params: p).send(:feedback_template_params)
      expect(fp[:channel_unique_id]).to eq('tenant-xyz')
      expect(fp[:channel_type]).to eq('MS_TEAMS')
    end

    it 'sets channel_unique_id to nil when channel context omits it' do
      p = params.deep_dup
      p[:metadata][:channel_context].delete(:channel_unique_id)
      intent = handler_class.new(params: p)
      expect(intent.send(:feedback_template_params)[:channel_unique_id]).to be_nil
    end

    it 'sets channel_unique_id and channel_type to nil when absent from channel_context' do
      p = params.deep_dup
      p[:metadata][:channel_context] = {
        scope: 'DM',
        conversation_id: 'conv-1',
        markdown_text: 'reset my password'
      }.with_indifferent_access
      intent = handler_class.new(params: p)
      fp = intent.send(:feedback_template_params)
      expect(fp[:channel_unique_id]).to be_nil
      expect(fp[:channel_type]).to be_nil
    end

    it 'sets channel_type to nil when channel_context omits channel_type (dig nil branch)' do
      p = params.deep_dup
      p[:metadata][:channel_context].delete(:channel_type)
      intent = handler_class.new(params: p)
      expect(intent.send(:feedback_template_params)[:channel_type]).to be_nil
    end

    it 'uses context_switched_conversation_id and dm_controls_scope when passed (|| / override branches)' do
      intent = handler_class.new(params: params)
      fp = intent.send(:feedback_template_params, 'DM', 'switched-conv-99')
      expect(fp[:conversation_id]).to eq('switched-conv-99')
      expect(fp[:context][:scope]).to eq('DM')
    end

    it 'falls back to conversation_id when context_switched_conversation_id is nil' do
      intent = handler_class.new(params: params)
      fp = intent.send(:feedback_template_params, 'DM', nil)
      expect(fp[:conversation_id]).to eq('conv-1')
    end

    it 'FeedbackIntent::Group builds the same template keys (channel_unique_id, channel_type) as Dm' do
      grp_params = params.deep_dup
      grp_params[:metadata][:channel_context][:scope] = 'GROUP'
      intent = described_class::Group.new(params: grp_params)
      fp = intent.send(:feedback_template_params, 'GROUP', nil)
      expect(fp[:channel_unique_id]).to eq('tenant-1')
      expect(fp[:channel_type]).to eq('ms_teams')
      expect(fp[:scope]).to eq('GROUP')
    end
  end

  describe 'handler routing' do
    it 'delegates DM to FeedbackIntent::V2DmHandler when account is on MS Teams V2' do
      allow(Account.current).to receive(:msteams_v2_account?).and_return(true)
      dm = instance_double(described_class::V2DmHandler, call: true)
      expect(described_class::V2DmHandler).to receive(:new).with(params: params).and_return(dm)
      expect(dm).to receive(:call)

      described_class.new(params: params).call
    end

    it 'delegates DM to FeedbackIntent::V1DmHandler when account is NOT on MS Teams V2' do
      allow(Account.current).to receive(:msteams_v2_account?).and_return(false)
      dm = instance_double(described_class::V1DmHandler, call: true)
      expect(described_class::V1DmHandler).to receive(:new).with(params: params).and_return(dm)
      expect(dm).to receive(:call)

      described_class.new(params: params).call
    end

    it 'delegates to FeedbackIntent::Group when metadata scope is GROUP (independent of MS Teams version)' do
      group_params = params.deep_dup
      group_params[:metadata][:channel_context][:scope] = 'GROUP'
      grp = instance_double(described_class::Group, call: true)
      expect(described_class::Group).to receive(:new).with(params: group_params).and_return(grp)
      expect(grp).to receive(:call)

      described_class.new(params: group_params).call
    end
  end

  describe '#call (V1DmHandler)' do
    before do
      allow(Account.current).to receive(:msteams_v2_account?).and_return(false)
      allow(Account.current).to receive(:virtual_agent_v3?).and_return(false)
    end

    it 'posts via V1::PostMessage with the A3 V1 feedback template and DM-scoped action ids' do
      built = { 'channelId' => 1, 'override' => { 'MS_TEAMS' => {} } }
      factory = instance_double(ServiceBot::Message::PayloadFactory, call: built)

      expect(ServiceBot::Message::PayloadFactory).to receive(:new) do |kwargs|
        expect(kwargs[:template]).to eq(:a3_msteams_feedback_buttons)
        expect(kwargs[:to]).to eq('user@example.com')
        values = kwargs[:values]
        expect(values[:thumbs_up_action_id]).to eq('FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES')
        expect(values[:thumbs_down_action_id]).to eq('FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO')
        expect(values[:virtual_agent_v3_enabled]).to be false
        expect(values[:scope]).to eq('DM')
        expect(values[:query_text]).to eq('reset my password')
        expect(values[:trace_id]).to eq('trace-from-quick-reply')
        factory
      end

      expect(ServiceBot::Actions::V1::PostMessage).to receive(:new).with(payload: built).and_return(double(call: true))
      expect(ServiceBot::Actions::PostMessage).not_to receive(:new)

      described_class.new(params: params).call
    end

    it 'sets virtual_agent_v3_enabled to true when the account flag is on' do
      allow(Account.current).to receive(:virtual_agent_v3?).and_return(true)

      captured = nil
      factory = instance_double(ServiceBot::Message::PayloadFactory, call: { stub: true })
      allow(ServiceBot::Message::PayloadFactory).to receive(:new) do |kwargs|
        captured = kwargs[:values]
        factory
      end
      allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(double(call: true))

      described_class.new(params: params).call
      expect(captured[:virtual_agent_v3_enabled]).to be true
    end

    it 'passes nil :to when channel_context has no user_email (safe-nav on line 23)' do
      p = params.deep_dup
      p[:metadata][:channel_context] = p[:metadata][:channel_context].except(:user_email)

      captured_to = nil
      factory = instance_double(ServiceBot::Message::PayloadFactory, call: { stub: true })
      allow(ServiceBot::Message::PayloadFactory).to receive(:new) do |kwargs|
        captured_to = kwargs[:to]
        factory
      end
      allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(double(call: true))
      allow(Kernel).to receive(:sleep)

      described_class::V1DmHandler.new(params: p).call

      expect(captured_to).to be_nil
    end

    it 'passes nil :to when metadata channel_context is nil (line 23 channel_context safe-nav)' do
      p = params.deep_dup
      p[:metadata] = { channel_context: nil }

      captured_to = nil
      factory = instance_double(ServiceBot::Message::PayloadFactory, call: { stub: true })
      expect(ServiceBot::Message::PayloadFactory).to receive(:new) do |kwargs|
        captured_to = kwargs[:to]
        factory
      end

      described_class::V1DmHandler.new(params: p).send(:feedback_payload)

      expect(captured_to).to be_nil
    end

    it 'passes the channel_context user_email as :to to PayloadFactory (covers v1_dm_handler.rb:23)' do
      built = { 'channelId' => 1 }
      pf = instance_double(ServiceBot::Message::PayloadFactory, call: built)
      expect(ServiceBot::Message::PayloadFactory).to receive(:new).with(
        hash_including(
          template: :a3_msteams_feedback_buttons,
          to: 'user@example.com',
          values: hash_including(:thumbs_up_action_id, :thumbs_down_action_id, :virtual_agent_v3_enabled),
          params: hash_including(:channel_context)
        )
      ).and_return(pf)
      expect(ServiceBot::Actions::V1::PostMessage).to receive(:new).with(payload: built).and_return(double(call: true))

      described_class.new(params: params).call
    end

    # Branch coverage for v1_dm_handler.rb:23 — `to: channel_context&.dig(:user_email)`
    # safe-nav else-branch (channel_context nil). Invokes V1DmHandler directly to avoid
    # the FeedbackIntent dispatcher's `dm_scope?` requirement.
    it 'passes nil :to when metadata.channel_context is missing (covers safe-nav else-branch on line 23)' do
      bare = {
        product_ticket_id: 'pt-bare',
        intent_params: {
          messages: [{ message_content: { content: 'x' }, reply_contents: reply_contents }]
        }
      }.with_indifferent_access

      built = { 'channelId' => 'nil-cc' }
      pf = instance_double(ServiceBot::Message::PayloadFactory, call: built)
      expect(ServiceBot::Message::PayloadFactory).to receive(:new).with(
        hash_including(
          template: :a3_msteams_feedback_buttons,
          to: nil,
          params: hash_including(channel_context: {})
        )
      ).and_return(pf)
      expect(ServiceBot::Actions::V1::PostMessage).to receive(:new).with(payload: built).and_return(double(call: true))

      described_class::V1DmHandler.new(params: bare).call
    end
  end

  describe '#call' do
    it 'posts summarised_feedback_controls via PostMessage (Freddy MS Teams action ids on adaptive card)' do
      allow(Account.current).to receive(:virtual_agent_v3?).and_return(false)
      allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)
      captured = nil
      expect(ServiceBot::Actions::PostMessage).to receive(:new) do |args|
        captured = args[:payload].with_indifferent_access
        double(call: true)
      end

      described_class.new(params: params).call

      card = captured.dig(:body, 'MS_TEAMS')
      expect(card[:type]).to eq('ADAPTIVE_CARD')
      card_json = card.to_json
      expect(card_json).to include('FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES')
      expect(card_json).to include('FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO')
    end

    it 'posts teams_channel_payload when scope is GROUP' do
      allow(Account.current).to receive(:virtual_agent_v3?).and_return(false)
      allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)
      group_params = params.deep_dup
      group_params[:metadata][:channel_context][:scope] = 'GROUP'

      captured = nil
      expect(ServiceBot::Actions::PostMessage).to receive(:new) do |args|
        captured = args[:payload].with_indifferent_access
        double(call: true)
      end

      described_class.new(params: group_params).call

      expect(captured[:body]).to be_present
      expect(captured.dig(:body, 'MS_TEAMS')).to be_present
    end

    it 'posts teams_dm_payload with DM feedback actions when GROUP and VA context switch' do
      allow(Account.current).to receive(:virtual_agent_v3?).and_return(false)
      allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)
      allow(User).to receive(:current).and_return(instance_double(User, id: 55_555))
      group_params = params.deep_dup
      group_params[:metadata][:channel_context][:scope] = 'GROUP'
      group_params[:metadata][:channel_context][:conversation_id] = 'thread-parent-1'
      switch_key = ServiceBot.va_scope_switch_ref_id('thread-parent-1')
      allow(BaseRedis).to receive(:key_exists?).with(switch_key).and_return(true)

      captured = nil
      expect(ServiceBot::Actions::PostMessage).to receive(:new) do |args|
        captured = args[:payload].with_indifferent_access
        double(call: true)
      end

      described_class.new(params: group_params).call

      expect(captured[:user_email]).to eq('user@example.com')
      card_json = captured.dig(:body, 'MS_TEAMS').to_json
      expect(card_json).to include('FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES')
      expect(card_json).to include('FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO')
    end

    it 'posts teams_channel_payload with IN_GROUP feedback actions when GROUP and no VA context switch key' do
      allow(Account.current).to receive(:virtual_agent_v3?).and_return(false)
      allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)
      allow(User).to receive(:current).and_return(instance_double(User, id: 55_555))
      group_params = params.deep_dup
      group_params[:metadata][:channel_context][:scope] = 'GROUP'
      group_params[:metadata][:channel_context][:conversation_id] = 'thread-parent-1'
      switch_key = ServiceBot.va_scope_switch_ref_id('thread-parent-1')
      allow(BaseRedis).to receive(:key_exists?).with(switch_key).and_return(false)

      captured = nil
      expect(ServiceBot::Actions::PostMessage).to receive(:new) do |args|
        captured = args[:payload].with_indifferent_access
        double(call: true)
      end

      described_class.new(params: group_params).call

      card_json = captured.dig(:body, 'MS_TEAMS').to_json
      expect(card_json).to include('FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES')
      expect(card_json).to include('FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_NO')
    end

    it 'uses dm_or_streaming_payload when MS Teams streaming is enabled in DM scope' do
      allow(Account.current).to receive(:virtual_agent_v3?).and_return(false)
      allow(Account.current).to receive(:mee_msteams_streaming?).and_return(true)
      allow(BaseRedis).to receive(:get_key).and_return('stream-ent-1')
      allow(BaseRedis).to receive(:remove_key)

      captured = nil
      expect(ServiceBot::Actions::PostMessage).to receive(:new) do |args|
        captured = args[:payload].with_indifferent_access
        double(call: true)
      end

      described_class.new(params: params).call

      expect(captured.dig(:body, 'MS_TEAMS', :entity_type)).to eq('STREAM_ENTITY')
    end
  end
end

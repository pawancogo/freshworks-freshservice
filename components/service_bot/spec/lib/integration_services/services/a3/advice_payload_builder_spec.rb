# frozen_string_literal: true

require 'spec_helper'

RSpec.describe IntegrationServices::Services::A3::AdvicePayloadBuilder, type: :unit do
  let(:account) do
    double('Account', id: 1, full_domain: 'test.host')
  end
  let(:user) do
    instance_double(
      'User',
      id: 99,
      email: 'agent@example.com',
      language: 'en',
      time_zone: 'UTC',
      customer?: false,
      user_acl_properties_from_cache: { requester: false, group_ids: [1], workspace_ids: ['ws1'] }
    )
  end
  let(:portal) { instance_double('Portal', id: 42) }

  let(:stub_ai_agent) do
    double(
      'StubAiAgent',
      agent_id: 100,
      additional_properties: { agent_variant_id: 'variant-123' }
    )
  end
  let(:stub_mapping) { double('StubAiAgentChannelMapping', ai_agent: stub_ai_agent) }
  let(:params) do
    {
      message: [
        {
          content: { markdown_text: 'Help with VPN' },
          channel_thread_id: nil,
          channel_message_id: 'msg-1'
        }
      ],
      channel_type: 'support_portal',
      request_id: 'req-123',
      preview: false,
      context: { rts_channel: nil }
    }.with_indifferent_access
  end

  def channel_context_from_params(raw_params)
    attrs = raw_params.to_h.with_indifferent_access
    msg = Array(attrs[:message]).first || {}
    ct = attrs[:channel_type].presence || attrs[:channelType].presence || 'support_portal'
    ctx = {
      event_type: :message_received,
      channel_type: ct,
      rts_channel: attrs.dig(:context, :rts_channel),
      markdown_text: msg.dig(:content, :markdown_text),
      dm_thread_id: msg[:channel_thread_id].presence || msg[:channel_message_id],
      is_parent_message: msg[:channel_thread_id].blank?
    }
    # Mirrors +IntegrationServices::Services::ServiceBot::EventHandlers::Msteams::MessageReceived#channel_context+.
    if ct.to_s.casecmp?('ms_teams')
      ctx[:scope] = attrs[:group_id].present? ? 'GROUP' : 'DM'
    end
    ctx
  end

  def builder_input(raw_params, extra = {})
    p = raw_params.to_h.with_indifferent_access
    msg = Array(p[:message]).first || {}
    {
      params: p,
      channel_context: channel_context_from_params(p),
      is_parent_message: msg[:channel_thread_id].blank?,
      query_text: msg.dig(:content, :markdown_text),
      product_ticket_id: msg[:channel_thread_id].presence || msg[:channel_message_id]
    }.merge(extra)
  end

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(User).to receive(:current).and_return(user)
    allow(::Portal).to receive(:current).and_return(nil)
    allow(account).to receive(:main_portal_from_cache).and_return(portal)
    allow(Thread.current).to receive(:[]).with(:message_uuid).and_return('fs-uuid-456')
    allow(AiAgentChannelMapping).to receive(:active_agent_channel_instance_mapping_from_cache)
      .with(1, 'support_portal', '42')
      .and_return(stub_mapping)
    allow_any_instance_of(described_class).to receive(:user_timezone).and_return('+00:00')
    allow_any_instance_of(described_class).to receive(:build_contact_properties).with(user).and_return({ 'email' => 'agent@example.com' })
  end

  describe '#build' do
    it 'returns JSON string of default payload' do
      result = described_class.new(builder_input(params)).build
      parsed = JSON.parse(result)

      expect(parsed['product_trigger_type']).to eq('ticket_handover_to_ai_agent')
      expect(parsed['product_ticket_id']).to eq('msg-1')
      expect(parsed['product_channel_id']).to eq(29) # support_portal from AI_AGENT_STUDIO_PRODUCT_CHANNEL_ID
      expect(parsed['product_user_id']).to eq(99)
      expect(parsed['bot_version_id']).to eq('variant-123')
      expect(parsed['bot_type']).to eq('agent')
      expect(parsed['bot_id']).to eq(100)
      expect(parsed['preview']).to be false
      expect(parsed['callback_url']).to eq('https://test.host/api/channel/service_bot/ai-agent/callback')
      expect(parsed.dig('payload', 'messages', 0, 'content')).to eq('Help with VPN')
      expect(parsed.dig('metadata', 'channel_context', 'user_email')).to eq('agent@example.com')
    end

    context 'when Freshchannel sends camelCase keys (requestId, channelType, channelUniqueId)' do
      let(:camel_case_params) do
        p = params.deep_dup.with_indifferent_access
        p.delete(:channel_type)
        p.delete(:request_id)
        p.merge!(
          channelType: 'MS_TEAMS',
          requestId: 'req-camel-99',
          client: { channelUniqueId: 'tenant-uuid-42' },
          message: [
            { content: { markdown_text: 'Help with VPN' }, channel_thread_id: nil, channel_message_id: 'msg-1' }
          ]
        )
      end

      before do
        allow(AiAgentChannelMapping).to receive(:active_agent_channel_instance_mapping_from_cache)
          .with(1, 'MS_TEAMS', 'tenant-uuid-42')
          .and_return(stub_mapping)
      end

      it 'reads request_id, MS Teams channel id, and workspace id from camelCase params' do
        result = described_class.new(builder_input(camel_case_params)).build
        parsed = JSON.parse(result)
        ctx = parsed['metadata']['channel_context']
        expect(ctx['request_id']).to eq('req-camel-99')
        expect(ctx['channel_unique_id']).to eq('tenant-uuid-42')
        expect(parsed['product_channel_id']).to eq(::ServiceBot::ChannelConstants::AI_AGENT_STUDIO_PRODUCT_CHANNEL_ID[:MS_TEAMS])
      end
    end

    it 'sets product_trigger_type from is_parent_message (ticket_handover_to_ai_agent vs note_create)' do
      parent = builder_input(params).merge(is_parent_message: true)
      note = builder_input(params).merge(is_parent_message: false)

      expect(JSON.parse(described_class.new(parent).build)['product_trigger_type']).to eq('ticket_handover_to_ai_agent')
      expect(JSON.parse(described_class.new(note).build)['product_trigger_type']).to eq('note_create')
    end

    it 'sets product_trigger_type to note_create when channel_thread_id is present' do
      p = params.merge(message: [{ content: { markdown_text: 'Follow up' }, channel_thread_id: 'thread-1', channel_message_id: 'msg-2' }])
      result = described_class.new(builder_input(p)).build
      parsed = JSON.parse(result)
      expect(parsed['product_trigger_type']).to eq('note_create')
      expect(parsed['product_ticket_id']).to eq('thread-1')
    end

    it 'puts query_text into payload.messages[].content (message_payload)' do
      result = described_class.new(builder_input(params)).build
      parsed = JSON.parse(result)
      expect(parsed.dig('payload', 'messages')).to eq([{ 'type' => 'text', 'content' => 'Help with VPN' }])
    end

    it 'merges channel_context onto base_channel_context (metadata)' do
      ctx = channel_context_from_params(params).merge(custom_trace: 'x-9')
      input = builder_input(params).merge(channel_context: ctx)
      parsed = JSON.parse(described_class.new(input).build)
      expect(parsed.dig('metadata', 'channel_context', 'custom_trace')).to eq('x-9')
      expect(parsed.dig('metadata', 'channel_context', 'account_id')).to eq(1)
    end

    it 'uses dm_thread_id from channel_thread_id when present, else channel_message_id' do
      p = params.merge(message: [{ content: { markdown_text: 'x' }, channel_thread_id: 't1', channel_message_id: 'm1' }])
      result = described_class.new(builder_input(p)).build
      parsed = JSON.parse(result)
      expect(parsed.dig('metadata', 'channel_context', 'dm_thread_id')).to eq('t1')
    end

    it 'defaults channel_type to support_portal when params channel_type is blank' do
      p = params.merge(channel_type: nil)
      result = described_class.new(builder_input(p)).build
      parsed = JSON.parse(result)
      expect(parsed['product_channel_id']).to eq(29)
      expect(parsed.dig('metadata', 'channel_context', 'channel_type')).to eq('support_portal')
    end

    it 'uses SLACK channel_type, product_channel_id 27, and client channel_unique_id for mapping' do
      p = params.merge(channel_type: 'SLACK', client: { channel_unique_id: '42' })
      allow(AiAgentChannelMapping).to receive(:active_agent_channel_instance_mapping_from_cache)
        .with(1, 'SLACK', '42')
        .and_return(stub_mapping)
      result = described_class.new(builder_input(p)).build
      parsed = JSON.parse(result)
      expect(parsed['product_channel_id']).to eq(27)
    end

    it 'normalizes uppercase SLACK channel_type from Slack payloads' do
      p = params.merge(channel_type: 'SLACK', client: { channel_unique_id: 'T0WPTS94J' })
      allow(AiAgentChannelMapping).to receive(:active_agent_channel_instance_mapping_from_cache)
        .with(1, 'SLACK', 'T0WPTS94J')
        .and_return(stub_mapping)
      result = described_class.new(builder_input(p)).build
      parsed = JSON.parse(result)
      expect(parsed['product_channel_id']).to eq(27)
      expect(parsed.dig('metadata', 'channel_context', 'channel_type')).to eq('SLACK')
    end

    it 'uses ms_teams channel type, product_channel_id 28, and channel_unique_id for mapping (MS_TEAMS branch)' do
      p = params.merge(channel_type: 'MS_TEAMS', client: { channel_unique_id: 'teams-42' })
      allow(AiAgentChannelMapping).to receive(:active_agent_channel_instance_mapping_from_cache)
        .with(1, 'MS_TEAMS', 'teams-42')
        .and_return(stub_mapping)
      result = described_class.new(builder_input(p)).build
      parsed = JSON.parse(result)
      expect(parsed['product_channel_id']).to eq(28)
      expect(parsed.dig('metadata', 'channel_context', 'scope')).to eq('DM')
    end

    it 'maps MS Teams when params channel_type is MS_TEAMS and channel_context carries channel_product metadata' do
      p = params.merge(channel_type: 'MS_TEAMS', client: { channel_unique_id: 'tenant-xyz' })
      ctx = {
        'channel_product' => 'ms_teams',
        'channel_unique_id' => 'tenant-xyz',
        'event_type' => 'message_received',
        'scope' => 'DM'
      }
      input = {
        params: p,
        channel_context: ctx,
        is_parent_message: true,
        query_text: 'Help with VPN',
        product_ticket_id: 'msg-1'
      }
      allow(AiAgentChannelMapping).to receive(:active_agent_channel_instance_mapping_from_cache)
        .with(1, 'MS_TEAMS', 'tenant-xyz')
        .and_return(stub_mapping)
      result = described_class.new(input).build
      parsed = JSON.parse(result)
      expect(parsed['product_channel_id']).to eq(28)
      # channel_type for A3 mapping comes from params; merged metadata keeps channel_product from channel_context.
      expect(parsed.dig('metadata', 'channel_context', 'channel_product')).to eq('ms_teams')
    end

    it 'uses MS_TEAMS from params for agent mapping even when channel_context also lists channel_product' do
      p = params.merge(channel_type: 'MS_TEAMS', client: { channel_unique_id: 'tenant-abc' })
      ctx = {
        'channel_product' => 'ms_teams',
        'channel_unique_id' => 'tenant-abc',
        'scope' => 'DM'
      }
      input = {
        params: p,
        channel_context: ctx,
        is_parent_message: true,
        query_text: 'Help with VPN',
        product_ticket_id: 'msg-1'
      }
      allow(AiAgentChannelMapping).to receive(:active_agent_channel_instance_mapping_from_cache)
        .with(1, 'MS_TEAMS', 'tenant-abc')
        .and_return(stub_mapping)
      result = described_class.new(input).build
      parsed = JSON.parse(result)
      expect(parsed['product_channel_id']).to eq(28)
      expect(parsed.dig('metadata', 'channel_context', 'channel_product')).to eq('ms_teams')
    end

    it 'uses portal id as channel_instance_id when channel_type is not SLACK or MS_TEAMS (else branch)' do
      expect(AiAgentChannelMapping).to receive(:active_agent_channel_instance_mapping_from_cache)
        .with(1, 'support_portal', '42')
        .and_return(stub_mapping)
      described_class.new(builder_input(params)).build
    end

    it 'merges user_acl_properties with build_contact_properties in contact_properties' do
      result = described_class.new(builder_input(params)).build
      parsed = JSON.parse(result)
      contact_props = parsed.dig('payload', 'contact_properties')
      expect(contact_props['requester']).to be false
      expect(contact_props['group_ids']).to eq([1])
      expect(contact_props['workspace_ids']).to eq(['ws1'])
      expect(contact_props['email']).to eq('agent@example.com')
    end

    it 'uses empty hash when user_acl_properties_from_cache returns nil (user_acl_properties)' do
      allow(user).to receive(:user_acl_properties_from_cache).and_return(nil)
      result = described_class.new(builder_input(params)).build
      parsed = JSON.parse(result)
      expect(parsed.dig('payload', 'contact_properties', 'email')).to eq('agent@example.com')
    end

    it 'sets is_requester from user.customer?' do
      allow(user).to receive(:customer?).and_return(true)
      result = described_class.new(builder_input(params)).build
      parsed = JSON.parse(result)
      expect(parsed.dig('payload', 'is_requester')).to be true
    end

    it 'sets preview from params' do
      p = params.merge(preview: true)
      result = described_class.new(builder_input(p)).build
      parsed = JSON.parse(result)
      expect(parsed['preview']).to be true
      expect(parsed.dig('payload', 'preview_config', 'preview')).to be true
    end

    it 'includes rts_channel in channel_context when present' do
      p = params.merge(context: { rts_channel: 'rts-1' })
      result = described_class.new(builder_input(p)).build
      parsed = JSON.parse(result)
      expect(parsed.dig('metadata', 'channel_context', 'rts_channel')).to eq('rts-1')
    end

    it 'sets is_parent_message true when channel_thread_id is blank' do
      result = described_class.new(builder_input(params)).build
      parsed = JSON.parse(result)
      expect(parsed.dig('metadata', 'channel_context', 'is_parent_message')).to be true
    end

    it 'sets is_parent_message false when channel_thread_id is present' do
      p = params.merge(message: [{ content: { markdown_text: 'x' }, channel_thread_id: 't1', channel_message_id: 'm1' }])
      result = described_class.new(builder_input(p)).build
      parsed = JSON.parse(result)
      expect(parsed.dig('metadata', 'channel_context', 'is_parent_message')).to be false
    end

    it 'uses Portal.current when set, else account.main_portal_from_cache' do
      expect(::Portal).to receive(:current).and_return(portal)
      described_class.new(builder_input(params)).build
    end

    it 'deployed_channel_agent resolves via active_agent_channel_instance_mapping_from_cache' do
      expect(AiAgentChannelMapping).to receive(:active_agent_channel_instance_mapping_from_cache)
        .with(1, 'support_portal', '42')
        .and_return(stub_mapping)
      described_class.new(builder_input(params)).build
    end
  end

  describe 'private helpers' do
    describe '#dm_thread_id' do
      it 'returns channel_thread_id when present (line 93)' do
        p = params.merge(message: [{ channel_thread_id: 'thr', channel_message_id: 'm1' }])
        builder = described_class.new(builder_input(p))
        expect(builder.send(:dm_thread_id)).to eq('thr')
      end

      it 'falls back to channel_message_id when channel_thread_id is blank' do
        p = params.merge(message: [{ channel_thread_id: nil, channel_message_id: 'm2' }])
        builder = described_class.new(builder_input(p))
        expect(builder.send(:dm_thread_id)).to eq('m2')
      end
    end

    describe '#first_message' do
      it 'memoizes first element of params.message (line 97)' do
        builder = described_class.new(builder_input(params))
        expect(builder.send(:first_message)[:channel_message_id]).to eq('msg-1')
      end

      it 'returns empty hash when message array is empty' do
        p = params.merge(message: [])
        builder = described_class.new(builder_input(p))
        expect(builder.send(:first_message)).to eq({})
      end
    end

    describe '#deployed_channel_agent' do
      it 'returns the ai_agent when cache returns a mapping with an agent' do
        builder = described_class.new(builder_input(params))
        expect(builder.send(:deployed_channel_agent)).to eq(stub_ai_agent)
      end

      context 'when active_agent_channel_instance_mapping_from_cache returns nil' do
        before do
          allow(AiAgentChannelMapping).to receive(:active_agent_channel_instance_mapping_from_cache)
            .with(1, 'support_portal', '42')
            .and_return(nil)
        end

        it 'raises ActiveRecord::RecordNotFound with channel_type and channel_instance_id' do
          builder = described_class.new(builder_input(params))
          expect do
            builder.send(:deployed_channel_agent)
          end.to raise_error(
            ActiveRecord::RecordNotFound,
            'No deployed agent found for channel type: support_portal, channel instance id: 42'
          )
        end

        it 'propagates from #build when building the payload' do
          expect do
            described_class.new(builder_input(params)).build
          end.to raise_error(
            ActiveRecord::RecordNotFound,
            'No deployed agent found for channel type: support_portal, channel instance id: 42'
          )
        end
      end

      context 'when mapping exists but ai_agent is nil' do
        before do
          allow(AiAgentChannelMapping).to receive(:active_agent_channel_instance_mapping_from_cache)
            .with(1, 'support_portal', '42')
            .and_return(double('Mapping', ai_agent: nil))
        end

        it 'raises ActiveRecord::RecordNotFound' do
          builder = described_class.new(builder_input(params))
          expect { builder.send(:deployed_channel_agent) }.to raise_error(ActiveRecord::RecordNotFound)
        end
      end

      context 'when cache is nil for a SLACK workspace' do
        let(:slack_params) do
          params.merge(channel_type: 'SLACK', client: { channel_unique_id: 'W123' })
        end

        before do
          allow(AiAgentChannelMapping).to receive(:active_agent_channel_instance_mapping_from_cache)
            .with(1, 'SLACK', 'W123')
            .and_return(nil)
        end

        it 'includes SLACK and channel_unique_id in the exception message' do
          builder = described_class.new(builder_input(slack_params))
          expect do
            builder.send(:deployed_channel_agent)
          end.to raise_error(
            ActiveRecord::RecordNotFound,
            'No deployed agent found for channel type: SLACK, channel instance id: W123'
          )
        end
      end
    end
  end

  describe 'INTENT_CALLBACK_PATH' do
    it 'is defined' do
      expect(described_class::INTENT_CALLBACK_PATH).to eq('/api/channel/service_bot/ai-agent/callback')
    end
  end

  describe '#user_timezone (private)' do
    before do
      allow_any_instance_of(described_class).to receive(:user_timezone).and_call_original
    end

    it 'returns formatted offset for user time zone' do
      user_with_tz = double('User',
        id: 99,
        email: 'agent@example.com',
        language: 'en',
        time_zone: 'America/New_York',
        customer?: false,
        user_acl_properties_from_cache: { requester: false, group_ids: [1], workspace_ids: ['ws1'] }
      )
      allow(User).to receive(:current).and_return(user_with_tz)

      builder = described_class.new(builder_input(params))
      result = builder.send(:user_timezone)

      expect(result).to match(/^[+-]\d{2}:\d{2}$/)
    end

    it 'handles UTC time zone' do
      user_with_utc = double('User',
        id: 99,
        email: 'agent@example.com',
        language: 'en',
        time_zone: 'UTC',
        customer?: false,
        user_acl_properties_from_cache: { requester: false, group_ids: [1], workspace_ids: ['ws1'] }
      )
      allow(User).to receive(:current).and_return(user_with_utc)

      builder = described_class.new(builder_input(params))
      result = builder.send(:user_timezone)

      expect(result).to eq('+00:00')
    end
  end

  describe 'preview mode' do
    let(:preview_params) do
      params.merge(
        preview: true,
        bot_id: 261472,
        bot_version_id: 272276
      )
    end

    describe '#preview?' do
      it 'returns true when params[:preview] is true' do
        builder = described_class.new(builder_input(preview_params))
        expect(builder.send(:preview?)).to be true
      end

      it 'returns false when params[:preview] is false' do
        builder = described_class.new(builder_input(params.merge(preview: false)))
        expect(builder.send(:preview?)).to be false
      end

      it 'returns false when params[:preview] is nil' do
        builder = described_class.new(builder_input(params.merge(preview: nil)))
        expect(builder.send(:preview?)).to be false
      end

      it 'memoizes the result so @params is read only once' do
        builder = described_class.new(builder_input(preview_params))
        builder.send(:preview?)
        expect(builder.instance_variable_get(:@preview)).to be true
      end
    end

    describe '#bot_id and #bot_version_id' do
      it 'reads bot_id and bot_version_id from params and stringifies them in preview mode' do
        expect(AiAgentChannelMapping).not_to receive(:active_agent_channel_instance_mapping_from_cache)

        result = described_class.new(builder_input(preview_params)).build
        parsed = JSON.parse(result)

        expect(parsed['bot_id']).to eq('261472')
        expect(parsed['bot_version_id']).to eq('272276')
        expect(parsed.dig('payload', 'agent_id')).to eq('261472')
      end

      it 'does not invoke deployed_channel_agent in preview mode' do
        builder = described_class.new(builder_input(preview_params))
        expect(builder).not_to receive(:deployed_channel_agent)

        builder.send(:bot_id)
        builder.send(:bot_version_id)
      end
    end

    describe '#preview_config and #preview_skill' do
      it 'returns empty preview_config when not in preview mode' do
        result = described_class.new(builder_input(params)).build
        parsed = JSON.parse(result)
        expect(parsed.dig('payload', 'preview_config')).to eq({})
      end

      it 'returns preview_config with only the preview flag when no workflow is given' do
        result = described_class.new(builder_input(preview_params)).build
        parsed = JSON.parse(result)
        expect(parsed.dig('payload', 'preview_config')).to eq('preview' => true)
        expect(parsed['preview']).to be true
      end

      it 'includes the skill block with stringified ids when workflow_id and workflow_version are present' do
        p = preview_params.merge(workflow_id: 142087, workflow_version: 1)
        result = described_class.new(builder_input(p)).build
        parsed = JSON.parse(result)

        expect(parsed.dig('payload', 'preview_config')).to eq(
          'preview' => true,
          'skill' => { 'skill_id' => '142087', 'skill_version_id' => '1' }
        )
        expect(parsed['preview']).to be true
      end

      it 'sets skill_version_id to empty string when workflow_version is absent' do
        p = preview_params.merge(workflow_id: 142087)
        result = described_class.new(builder_input(p)).build
        parsed = JSON.parse(result)

        expect(parsed.dig('payload', 'preview_config', 'skill')).to eq(
          'skill_id' => '142087',
          'skill_version_id' => ''
        )
      end
    end
  end
end

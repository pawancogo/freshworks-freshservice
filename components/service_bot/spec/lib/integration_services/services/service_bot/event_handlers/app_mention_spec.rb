# frozen_string_literal: true

require 'spec_helper'
RSpec.describe IntegrationServices::Services::ServiceBot::EventHandlers::AppMention do
  class VirtualAgentEnabledApp
    def configs
      { 'virtual_agent' => true }
    end
  end

  class VirtualAgentDisabledApp
    def configs
      { 'virtual_agent' => false }
    end
  end

  def input(application = VirtualAgentEnabledApp.new)
    {
      params: params,
      request_id: 'bb504a0d-6b7f-4212-926b-5faf0ae71ddd',
      profile_unique_id: 'sample@freshservice.com',
      application: application
    }.with_indifferent_access
  end

  # rubocop:disable Style/StringLiterals, Layout/SpaceAroundOperators
  def params(query_text: '<@U02420KALA0> printer issues')
    { "channel_message_id" => "1622812753.000800", "group_id" => 1401, "actor_user" => { "role" => 1, "user_id" => 107898, "profile" => { "is_bot" => false, "name" => "Gnanasuriyan Gnanaoli", "external_user_id" => "U01H2FWMTK3", "profile_id" => 84144, "is_oauth_done" => 1, "profile_unique_id" => "sample@freshservice.com", "bot" => false } }, "event" => "APP_MENTION", "channel_type" => "SLACK", "client" => { "name" => "fs-bifrost-test", "account_domain" => "suryabot-jun-3-prestaging.freshmrr.com", "account_cname" => "", "channel_unique_id" => "T01E2HECPHA", "owner_application_id" => 3, "account_id" => 1, "channel_id" => 7839866231326566167, "org_id" => 320442483083144950, "application_id" => 15 }, "request_id" => "0737885b-4d6b-42a7-8125-81dd674e8c7a", "metadata" => { "requestTag" => "0737885b-4d6b-42a7-8125-81dd674e8c7a" }, "message" => { "attachments": [{ "file_name": "sample.txt", "id": "123", "url": "https://freshchannel-testing.s3.amazonaws.com", "file_size": 0}], "values" => {}, "content" => { "markdown_text" => query_text, "text" => query_text, "type" => "TEXT" } }, "received_at" => 1622812753872, "version" => "channel", "id" => "slack", "format" => "json", "controller" => "channel/message", "action" => "message" }
  end

  # rubocop:enable Style/StringLiterals, Layout/SpaceAroundOperators

  before do
    allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(false)
  end

  it 'includes CommonMethods module' do
    expect(described_class.ancestors).to include(::ServiceBot::EventHandlers::CommonMethods)
  end

  describe '#group_source?' do
    it 'returns true so CommonMethods#notify_va_not_configured skips non-group Slack paths' do
      @agent.make_current
      handler = described_class.new(input)
      expect(handler.send(:group_source?)).to be(true)
    end
  end

  context 'when virtual agent toggle is enabled' do
    it 'calls advice api' do
      workspace_resource = double('WorkspaceResource', configs: { 'virtual_agent' => true })
      allow(ServiceBot::Slack::WorkspaceResource).to receive(:new).and_return(workspace_resource)
      @agent.make_current
      app_mention = IntegrationServices::Services::ServiceBot::EventHandlers::AppMention.new(input)
      # stub
      stub_request(:post, "#{MlServiceConfig[:freddy_advice][:base_path]}#{MlServiceConfig[:freddy_advice][:advice_path]}").to_return(body: {}.to_json, status: 200)
      # stub
      expect(app_mention.call).to be_truthy
      expect(app_mention.call.body).to eq '{}'
    end

    it 'removes the mentions info from query text' do
      @agent.make_current
      app_mention = IntegrationServices::Services::ServiceBot::EventHandlers::AppMention.new(input)
      stripped_query_text = app_mention.send(:query_text)
      expect(stripped_query_text).to eq('printer issues')
    end

    it 'strips FC_BOT tag from markdown_text so flattened :text bot label is not sent to advice' do
      @agent.make_current
      md = '<FC_BOT:U07PJA56DT7:Servicebot Staging> need adobe access'
      flat = 'Servicebot Staging need adobe access'
      p = params(query_text: md).deep_merge('message' => { 'content' => { 'markdown_text' => md, 'text' => flat, 'type' => 'TEXT' } })
      app_mention = IntegrationServices::Services::ServiceBot::EventHandlers::AppMention.new(input.merge(params: p))
      expect(app_mention.send(:query_text)).to eq('need adobe access')
    end

    it 'strips <!channel> and <!here> mentions from query text' do
      @agent.make_current
      app_mention = IntegrationServices::Services::ServiceBot::EventHandlers::AppMention.new(
        input.deep_merge(params: params(query_text: '<@U02420KALA0> <!channel> <!here> VPN down'))
      )
      expect(app_mention.send(:query_text)).to eq('VPN down')
    end

    it 'strips <FC...> tags from query text' do
      @agent.make_current
      app_mention = IntegrationServices::Services::ServiceBot::EventHandlers::AppMention.new(
        input.deep_merge(params: params(query_text: '<@U02420KALA0> reset password <FC_TAG_123>'))
      )
      expect(app_mention.send(:query_text)).to eq('reset password')
    end

    it 'strips all regex patterns together and squishes whitespace' do
      @agent.make_current
      app_mention = IntegrationServices::Services::ServiceBot::EventHandlers::AppMention.new(
        input.deep_merge(params: params(query_text: '<@U02420KALA0>  <!here>  need help  <FC_DATA>  please'))
      )
      expect(app_mention.send(:query_text)).to eq('need help please')
    end

    context 'when in enterprise plan' do
      it 'sends intent preference for smalltalk and static actions as true' do
        @agent.make_current
        allow(Account.current).to receive(:virtual_agent_with_esm?).and_return(true)
        app_mention = IntegrationServices::Services::ServiceBot::EventHandlers::AppMention.new(input)
        payload = app_mention.send(:payload)
        expect(payload[:intent_preferences][:smalltalk_enabled]).to be true
        expect(payload[:intent_preferences][:static_actions_enabled]).to be true
      end
    end

    context 'when in lower plan' do
      it 'sends intent preference of smalltalk, service items, and articles as false. Send static actions as true' do
        @agent.make_current
        allow(Account.current).to receive(:virtual_agent_with_esm?).and_return(false)
        app_mention = IntegrationServices::Services::ServiceBot::EventHandlers::AppMention.new(input)
        payload = app_mention.send(:payload)
        expect(payload[:intent_preferences][:smalltalk_enabled]).to be false
        expect(payload[:intent_preferences][:service_items_enabled]).to be false
        expect(payload[:intent_preferences][:solution_articles_enabled]).to be false
        expect(payload[:intent_preferences][:static_actions_enabled]).to be true
      end
    end
  end

  context 'when virtual agent toggle is disabled' do
    it 'does not call advice api' do
      workspace_resource = double('WorkspaceResource', configs: { 'virtual_agent' => false })
      allow(ServiceBot::Slack::WorkspaceResource).to receive(:new).and_return(workspace_resource)
      @agent.make_current
      app_mention = IntegrationServices::Services::ServiceBot::EventHandlers::AppMention.new(input(VirtualAgentDisabledApp.new))
      # stub
      stub_request(:post, "#{MlServiceConfig[:freddy_advice][:base_path]}#{MlServiceConfig[:freddy_advice][:advice_path]}").to_return(body: {}.to_json, status: 200)
      # stub
      expect(app_mention.call).to be_truthy
      expect(app_mention.call.is_a?(String)).to be true
    end

    it 'notifies user that virtual agent is not configured' do
      workspace_resource = double('WorkspaceResource', configs: { 'virtual_agent' => false })
      allow(ServiceBot::Slack::WorkspaceResource).to receive(:new).and_return(workspace_resource)
      va_not_configured = instance_double(ServiceBot::Message::Slack::VaNotConfigured)
      allow(ServiceBot::Message::Slack::VaNotConfigured).to receive(:new).with(hash_including(:params)).and_return(va_not_configured)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.inline! do
        @agent.make_current
        expect(va_not_configured).to receive(:call)
        IntegrationServices::Services::ServiceBot::EventHandlers::AppMention.new(input(VirtualAgentDisabledApp.new)).call
        expect(Sidekiq::Queues.jobs_by_worker['ServiceBot::Message::NotificationsWorker']).to be_truthy
      end
    end

    it 'enqueues NotificationsWorker with merged channel_context and handler va_not_configured (group Slack path)' do
      workspace_resource = double('WorkspaceResource', configs: { 'virtual_agent' => false })
      allow(ServiceBot::Slack::WorkspaceResource).to receive(:new).and_return(workspace_resource)
      @agent.make_current
      app_mention = IntegrationServices::Services::ServiceBot::EventHandlers::AppMention.new(input(VirtualAgentDisabledApp.new))
      expected_payload = app_mention.send(:channel_context).merge(handler: :va_not_configured)
      expect(SidekiqWorker).to receive(:enqueue).with(::ServiceBot::Message::NotificationsWorker, expected_payload)
      app_mention.call
    end
  end

  context 'when event type is APP_MENTION' do
    it 'sends intent preference for smalltalk, static actions, hybrid response as true' do
      @agent.make_current
      app_mention = IntegrationServices::Services::ServiceBot::EventHandlers::AppMention.new(input)
      payload = app_mention.send(:payload)
      expect(payload[:intent_preferences][:hybrid_response_enabled]).to be true
      expect(payload[:intent_preferences][:hybrid_response_size]).to eq(10)
      expect(payload[:intent_preferences][:smalltalk_enabled]).to be true
      expect(payload[:intent_preferences][:static_actions_enabled]).to be true
    end
  end

  context 'when va_summarize flag is enabled' do
    before do
      allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
    end
    context 'when conversational_support_in_slack_channel is enabled' do
      it 'sends servicebot_chatgpt flag as true and coversational_form_fill as true' do
        @agent.make_current
        allow(Account.current).to receive(:conversational_support_in_slack_channel?).and_return(true)
        app_mention = IntegrationServices::Services::ServiceBot::EventHandlers::AppMention.new(input)
        payload = app_mention.send(:payload)
        expect(payload[:intent_preferences][:chatgpt_enabled]).to be true
        expect(payload[:intent_preferences][:coversational_form_fill]).to be true
      end
    end

    context 'when conversational_support_in_slack_channel is disabled' do
      it 'sends servicebot_chatgpt flag as false and coversational_form_fill as false' do
        @agent.make_current
        allow(Account.current).to receive(:conversational_support_in_slack_channel?).and_return(false)
        app_mention = IntegrationServices::Services::ServiceBot::EventHandlers::AppMention.new(input)
        payload = app_mention.send(:payload)
        expect(payload[:intent_preferences][:chatgpt_enabled]).to be false
        expect(payload[:intent_preferences][:coversational_form_fill]).to be false
      end
    end

    context 'when multiturn_support_in_slack_channel flag is enabled' do
      context 'when a message is initiated from group scope' do
        it 'sets group_scope_multiturn_enabled as true' do
          @agent.make_current
          allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
          allow(Account.current).to receive(:multiturn_support_in_slack_channel?).and_return(true)
          allow(Account.current).to receive(:conversational_support_in_slack_channel?).and_return(true)
          app_mention = IntegrationServices::Services::ServiceBot::EventHandlers::AppMention.new(input)
          payload = app_mention.send(:payload)
          expect(payload[:intent_preferences][:group_scope_multiturn_enabled]).to be true
        end
      end

      context 'when a message is initiated from DM scope' do
        it 'sets group_scope_multiturn_enabled as false' do
          @agent.make_current
          allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
          allow(Account.current).to receive(:multiturn_support_in_slack_channel?).and_return(true)
          app_mention = IntegrationServices::Services::ServiceBot::EventHandlers::AppMention.new(input)
          payload = app_mention.send(:payload)
          expect(payload[:intent_preferences][:group_scope_multiturn_enabled]).to be false
        end
      end
    end

    context 'when multiturn_support_in_slack_channel flag is not enabled' do
      context 'when a message is initiated from group scope' do
        it 'sets group_scope_multiturn_enabled as false' do
          @agent.make_current
          allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
          allow(Account.current).to receive(:multiturn_support_in_slack_channel?).and_return(false)
          app_mention = IntegrationServices::Services::ServiceBot::EventHandlers::AppMention.new(input)
          payload = app_mention.send(:payload)
          expect(payload[:intent_preferences][:group_scope_multiturn_enabled]).to be false
        end
      end
    end

    context 'when slack_dm_thread_support flag is enabled' do
      it 'adds is_parent_message in the channel context' do
        @agent.make_current
        allow(Account.current).to receive(:slack_dm_thread_support?).and_return(true)
        allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
        app_mention = IntegrationServices::Services::ServiceBot::EventHandlers::AppMention.new(input)
        payload = app_mention.send(:payload)
        expect(payload[:intent_preferences][:threaded_conversations_enabled]).to be true
        expect(payload[:channel_context][:is_parent_message]).to be true
      end
    end

    context 'when multi modal support is enabled' do
      it 'adds query_text_with_attachments and attachments in the payload' do
        @agent.make_current
        allow(Account.current).to receive(:mee_multi_modal_support?).and_return(true)
        app_mention = IntegrationServices::Services::ServiceBot::EventHandlers::AppMention.new(input)
        payload = app_mention.send(:payload)
        expect(payload[:query_text_with_attachments]).to eq('printer issues')
        expect(payload[:attachments]).to eq([{ 'file_name' => 'sample.txt', 'id' => '123', 'url' => 'https://freshchannel-testing.s3.amazonaws.com', 'file_size' => 0 }])
      end
    end

    context 'when slack_dm_thread_support flag is not enabled' do
      it 'is_parent_message is not added in the channel context' do
        @agent.make_current
        allow(Account.current).to receive(:slack_dm_thread_support?).and_return(false)
        allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
        app_mention = IntegrationServices::Services::ServiceBot::EventHandlers::AppMention.new(input)
        payload = app_mention.send(:payload)
        expect(payload[:intent_preferences][:threaded_conversations_enabled]).to be false
        expect(payload[:channel_context][:is_parent_message]).to be nil
      end
    end

    context 'when validating channel_context' do
      it 'includes channel_name' do
        @agent.make_current
        allow_any_instance_of(ServiceBot::Slack::ChannelName).to receive(:call).and_return('sample group')
        payload = IntegrationServices::Services::ServiceBot::EventHandlers::AppMention.new(input).send(:payload)
        expect(payload[:channel_context][:channel_name]).to eq('sample group')
      end
    end

    describe '#channel_name' do
      it 'delegates to ServiceBot::Slack::ChannelName' do
        @agent.make_current
        channel_name_instance = instance_double(ServiceBot::Slack::ChannelName, call: 'engineering-help')
        expect(ServiceBot::Slack::ChannelName).to receive(:new).with(params: anything).and_return(channel_name_instance)
        app_mention = IntegrationServices::Services::ServiceBot::EventHandlers::AppMention.new(input)
        expect(app_mention.send(:channel_name)).to eq('engineering-help')
      end
    end

    context 'when va_summarize_enabled is enabled' do
      it 'includes metered_session_id in the payload' do
        @agent.make_current
        allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
        allow(BaseRedis).to receive(:get_key).and_return('sample_session_id')
        payload = IntegrationServices::Services::ServiceBot::EventHandlers::AppMention.new(input).send(:advice_payload)
        expect(payload[:metered_session_id]).to eq('sample_session_id')

      end
    end
  end

  context 'when chat_ai_agent_studio is enabled (A3 path)' do
    let(:ai_agent) do
      double('AiAgent', agent_id: 100, additional_properties: { agent_variant_id: 'variant-123' })
    end
    let(:channel_mapping) { double('AiAgentChannelMapping', ai_agent: ai_agent) }

    before do
      allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
      allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?).and_return(true)
      allow_any_instance_of(described_class).to receive(:chat_ai_agent_deployed_in_account_level?).and_return(true)
      allow(AiAgentChannelMapping).to receive(:active_agent_channel_instance_mapping_from_cache)
        .with(@account.id, 'SLACK', 'T01E2HECPHA')
        .and_return(channel_mapping)
      allow(BaseRedis).to receive(:key_exists?).and_return(false)
    end

    it 'calls A3 portal advice with built payload' do
      workspace_resource = double('WorkspaceResource', configs: { 'virtual_agent' => true })
      allow(ServiceBot::Slack::WorkspaceResource).to receive(:new).and_return(workspace_resource)
      @agent.make_current

      payload_builder = instance_double('IntegrationServices::Services::A3::AdvicePayloadBuilder')
      expect(IntegrationServices::Services::A3::AdvicePayloadBuilder)
        .to receive(:new)
        .with(
          hash_including(
            params: kind_of(Hash),
            channel_context: kind_of(Hash),
            query_text: anything,
            product_ticket_id: anything,
            is_parent_message: anything
          )
        )
        .and_return(payload_builder)
      allow(payload_builder).to receive(:build).and_return('{"payload":"json"}')

      a3_advice = instance_double(IntegrationServices::Services::A3::Advice)
      expect(IntegrationServices::Services::A3::Advice)
        .to receive(:new)
        .with(payload: '{"payload":"json"}')
        .and_return(a3_advice)
      expect(a3_advice).to receive(:call).and_return('a3-ok')

      result = IntegrationServices::Services::ServiceBot::EventHandlers::AppMention.new(input).call
      expect(result).to eq('a3-ok')
    end

    it 'notifies va not configured when no agent is deployed on channel' do
      workspace_resource = double('WorkspaceResource', configs: { 'virtual_agent' => true })
      allow(ServiceBot::Slack::WorkspaceResource).to receive(:new).and_return(workspace_resource)
      allow(AiAgentChannelMapping).to receive(:active_agent_channel_instance_mapping_from_cache)
        .with(@account.id, 'SLACK', 'T01E2HECPHA')
        .and_return(nil)

      va_not_configured = instance_double(ServiceBot::Message::Slack::VaNotConfigured)
      allow(ServiceBot::Message::Slack::VaNotConfigured).to receive(:new).with(hash_including(:params)).and_return(va_not_configured)

      @agent.make_current
      Sidekiq::Testing.inline! do
        expect(va_not_configured).to receive(:call)
        IntegrationServices::Services::ServiceBot::EventHandlers::AppMention.new(input).call
      end
    end
  end

  context 'payload channel_context and VA intent coverage' do
    it 'includes ext_channel_id from ext_conversation_id' do
      @agent.make_current
      p = params.merge('ext_conversation_id' => 'ext-conv-99')
      payload = described_class.new(input.merge(params: p)).send(:payload)
      expect(payload[:channel_context][:ext_channel_id]).to eq('ext-conv-99')
    end

    it 'includes INTENT_PREFERENCES in channel_context when agent studio is disabled' do
      @agent.make_current
      payload = described_class.new(input).send(:payload)
      expect(payload[:channel_context][:intent_preferences]).to eq(described_class::INTENT_PREFERENCES)
    end

    it 'omits channel_context intent_preferences when agent studio is enabled' do
      @agent.make_current
      allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
      allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?).and_return(true)
      allow_any_instance_of(described_class).to receive(:chat_ai_agent_deployed_in_account_level?).and_return(true)
      payload = described_class.new(input).send(:payload)
      expect(payload[:channel_context][:intent_preferences]).to be_nil
    end

    it 'sets contains_attachment when message has content_parts and chatgpt is enabled' do
      @agent.make_current
      allow(Account.current).to receive(:virtual_agent_with_esm?).and_return(true)
      allow(Account.current).to receive(:conversational_support_in_slack_channel?).and_return(true)
      allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
      p = params.deep_merge('message' => { 'content_parts' => ['blob'] })
      payload = described_class.new(input.merge(params: p)).send(:payload)
      expect(payload[:intent_preferences][:contains_attachment]).to be(true)
    end

    it 'passes MEE account flags into va intent preferences' do
      @agent.make_current
      allow(Account.current).to receive(:virtual_agent_with_esm?).and_return(true)
      allow(Account.current).to receive(:mee_agent_live_handover?).and_return(true)
      allow(Account.current).to receive(:mee_va_common_search_threshold?).and_return(true)
      allow(Account.current).to receive(:mee_channel_form_filling_disabled?).and_return(true)
      payload = described_class.new(input).send(:payload)
      expect(payload[:intent_preferences][:agent_handover_flow_enabled]).to be(true)
      expect(payload[:intent_preferences][:common_search_threshold_enabled]).to be(true)
      expect(payload[:intent_preferences][:channel_form_filling_disabled]).to be(true)
    end

    it 'merges threaded context from agent studio when Slack DM thread support is off' do
      @agent.make_current
      allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
      allow(Account.current).to receive(:slack_dm_thread_support?).and_return(false)
      allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
      allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?).and_return(true)
      allow_any_instance_of(described_class).to receive(:chat_ai_agent_deployed_in_account_level?).and_return(true)
      payload = described_class.new(input).send(:payload)
      expect(payload[:intent_preferences][:threaded_conversations_enabled]).to be(true)
      expect(payload[:channel_context][:is_parent_message]).to be(true)
    end

    it 'sets is_parent_message to false when channel_thread_id is present and threading is enabled' do
      @agent.make_current
      allow(Account.current).to receive(:slack_dm_thread_support?).and_return(true)
      allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
      p = params.merge(channel_thread_id: '1622812754.000900')
      payload = described_class.new(input.merge(params: p)).send(:payload)
      expect(payload[:channel_context][:is_parent_message]).to be(false)
    end
  end
end

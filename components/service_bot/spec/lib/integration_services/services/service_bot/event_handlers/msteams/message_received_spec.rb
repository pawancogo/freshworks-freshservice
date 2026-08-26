# frozen_string_literal: true

require 'spec_helper'
RSpec.describe IntegrationServices::Services::ServiceBot::EventHandlers::Msteams::MessageReceived do
  include IntegrationsHelper

  before(:each) do
    allow_any_instance_of(Account).to receive(:chat_ai_agent_studio_enabled?).and_return(false)
  end

  def dm_params
    { "metadata" => { "request_tag" => "abfc4593-490a-4a6b-8604-99799a30014f" }, "app_users" => [{ "role" => 2, "user_id" => User.current.id, "profile" => { "is_oauth_done" => 3, "bot" => false, "profile_id" => User.current.id, "name" => "Rehaan  Haider", "is_bot" => false, "profile_unique_id" => User.current.email, "external_user_id" => "d220e5d4-f0fd-4ad6-92f7-628c59b4c57d" }, "external_user_id" => "7839866231327310469" }], "app_user_ids" => [7839866231327310469], "message" => { "attachments": [{ "file_name": "sample.txt", "id": "123", "url": "https://freshchannel-testing.s3.amazonaws.com", "file_size": 0}], "values" => {}, "content" => { "text" => "hi", "type" => "TEXT", "markdown_text": "VPN Issues <FC_BOT:USERVICEBOT> " } }, "version" => "channel", "channel_message_id" => "1687839185118", "channel_thread_id" => "a:1tRCPZ5V4_F74fXDMNDufUJa6aC2cg7jZX5YQ0zbvnBf2MQt4RsNUH9P5xZwpeC1briHUxRLuAxCWIXcO-zr70LC8_mBorhCKXesN2G_zcBlS6Nol3cBwgjBTRDJadNw6", "received_at" => 1687839185921, "client" => { "channel_unique_id" => "abe92291-f109-4e88-9d54-2259bb87bd6c", "account_id" => 940000002, "account_domain" => "acmecorp.freshttl.com", "app_version" => "2", "org_id" => 460350611790661229, "owner_application_id" => 3, "application_id" => 3, "channel_id" => 7839866231326604751 }, "event" => "MESSAGE_RECEIVED", "region" => "freshttl.com", "channel_type" => "MS_TEAMS", "bundle" => { "type" => "None" }, "request_id" => "abfc4593-490a-4a6b-8604-99799a30014f" }.with_indifferent_access
  end

  def group_params(is_bot_mentioned: false, markdown_text: 'hi hhh\n', text: '<at>ServiceBot (Freshttl)</at> associate', channel_message_id: '1687839223657')
    { "metadata" => { "request_tag" => "b2220d2d-e1a3-42cc-a762-5be69ac68ae2" }, "app_users" => [{ "role" => 2, "user_id" => User.current.id, "profile" => { "is_oauth_done" => 3, "bot" => false, "profile_id" => User.current.id, "name" => "Rehaan  Haider", "is_bot" => false, "profile_unique_id" => User.current.email, "external_user_id" => "d220e5d4-f0fd-4ad6-92f7-628c59b4c57d" }, "external_user_id" => "7839866231327310469" }], "app_user_ids" => [7839866231327310469], "message" => { "values" => {}, "content" => { "text" => text, "type" => "TEXT", markdown_text: markdown_text } }, "version" => "channel", "channel_message_id" => channel_message_id, "ext_conversation_id" => "19:ucGMaEgUmN-IxiYg61GrGoe0c3Zy_pkf3zg1dE0g9bY1@thread.tacv2", "channel_thread_id" => "1687839223657", "group_parent_id" => 3789, "group_id" => 7839866231326692752, "received_at" => 1687839225252, "client" => { "channel_unique_id" => "abe92291-f109-4e88-9d54-2259bb87bd6c", "account_id" => 940000002, "account_domain" => "acmecorp.freshttl.com", "app_version" => "2", "org_id" => 460350611790661229, "owner_application_id" => 3, "application_id" => 3, "channel_id" => 7839866231326604751 }, "event" => "MESSAGE_RECEIVED", "is_bot_mentioned": is_bot_mentioned, "region" => "freshttl.com", "channel_type" => "MS_TEAMS", "bundle" => { "type" => "None" }, "request_id" => "b2220d2d-e1a3-42cc-a762-5be69ac68ae2" }.with_indifferent_access
  end

  context 'when ml suggestions are not enabled for enterprise account' do
    it 'responds with advice payload with static actions, small talk intents enabled' do
      @agent.make_current
      @account.installed_applications.with_name('msteams').destroy_all
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      message_received = IntegrationServices::Services::ServiceBot::EventHandlers::Msteams::MessageReceived.new({ params: dm_params, application: create_msteams_installation }.with_indifferent_access)
      message_received.call
      intent_preferences_payload = message_received.send(:payload)[:intent_preferences]
      expect(intent_preferences_payload[:solution_articles_enabled]).to eq(false)
      expect(intent_preferences_payload[:service_items_enabled]).to eq(false)
      expect(intent_preferences_payload[:static_actions_enabled]).to eq(true)
      expect(intent_preferences_payload[:smalltalk_enabled]).to eq(false)
      expect(intent_preferences_payload[:hybrid_response_enabled]).to eq(false)
    end
  end

  context 'when ml suggestions are enabled for enterprise account' do
    it 'responds with advice payload with all intents enabled' do
      @agent.make_current
      @account.installed_applications.with_name('msteams').destroy_all
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      message_received = IntegrationServices::Services::ServiceBot::EventHandlers::Msteams::MessageReceived.new({ params: dm_params, application: create_msteams_installation(ml_suggestions: true) }.with_indifferent_access)
      message_received.call
      intent_preferences_payload = message_received.send(:payload)[:intent_preferences]
      expect(intent_preferences_payload[:solution_articles_enabled]).to eq(true)
      expect(intent_preferences_payload[:service_items_enabled]).to eq(true)
      expect(intent_preferences_payload[:static_actions_enabled]).to eq(true)
      expect(intent_preferences_payload[:smalltalk_enabled]).to eq(true)
      expect(intent_preferences_payload[:hybrid_response_enabled]).to eq(true)
    end
  end

  context 'when requests comes from lower plan account' do
    it 'responds with advice payload with only static actions enabled' do
      @agent.make_current
      @account.installed_applications.with_name('msteams').destroy_all
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(false)
      message_received = IntegrationServices::Services::ServiceBot::EventHandlers::Msteams::MessageReceived.new({ params: group_params, application: create_msteams_installation(ml_suggestions: true) }.with_indifferent_access)
      message_received.call
      intent_preferences_payload = message_received.send(:payload)[:intent_preferences]
      expect(intent_preferences_payload[:solution_articles_enabled]).to eq(false)
      expect(intent_preferences_payload[:service_items_enabled]).to eq(false)
      expect(intent_preferences_payload[:static_actions_enabled]).to eq(true)
      expect(intent_preferences_payload[:smalltalk_enabled]).to eq(false)
      expect(intent_preferences_payload[:hybrid_response_enabled]).to eq(false)
    end
  end

  context 'when chatgpt flag is enabled' do
    it 'sends servicebot_chatgpt flag as true' do
      @agent.make_current
      Account.current.configs.find_or_initialize_by(config_type: Config::TYPES[:freddy]).update(config: { "va_summarize": true })
      expect_any_instance_of(IntegrationServices::Services::Freddy::Advice).to receive(:call).once
      allow_any_instance_of(Account).to receive(:servicebot_chatgpt?).and_return(true)
      message_received = IntegrationServices::Services::ServiceBot::EventHandlers::Msteams::MessageReceived.new({ params: dm_params, application: create_msteams_installation(ml_suggestions: true) }.with_indifferent_access)
      message_received.call
      intent_preferences_payload = message_received.send(:payload)[:intent_preferences]
      expect(intent_preferences_payload[:chatgpt_enabled]).to eq(true)
    end
  end

  context 'when scope is GROUP' do
    it 'does make call to group handlers' do
      @agent.make_current
      expect_any_instance_of(ServiceBot::Message::Msteams::Group::AssociateHandler).to receive(:call).once
      message_received = IntegrationServices::Services::ServiceBot::EventHandlers::Msteams::MessageReceived.new({ params: group_params, application: create_msteams_installation(ml_suggestions: true) }.with_indifferent_access)
      message_received.call
    end
  end

  context 'when conversational_support_in_msteams_channel flag is enabled' do
    context 'when scope is GROUP and bot is not mentioned' do
      it 'return event as message_received' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
        message_received = IntegrationServices::Services::ServiceBot::EventHandlers::Msteams::MessageReceived.new({ params: group_params, application: create_msteams_installation(ml_suggestions: true) }.with_indifferent_access)
        message_received.call
        expect(message_received.send(:payload).dig(:channel_context, :event_type)).to eq(:message_received)
      end
    end

    context 'when scope is DM' do
      it 'return event type as message_received' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
        allow(IntegrationServices::Services::Freddy::Advice).to receive(:new).with(params: anything, payload: anything).and_return(double('Advice', call: 'success'))
        message_received = IntegrationServices::Services::ServiceBot::EventHandlers::Msteams::MessageReceived.new({ params: dm_params, application: create_msteams_installation(ml_suggestions: true) }.with_indifferent_access)
        message_received.call
        expect(message_received.send(:payload).dig(:channel_context, :event_type)).to eq(:message_received)
      end
    end

    context 'when scope is GROUP and bot is mentioned' do
      it 'return event as app_mention' do
        @agent.make_current
        allow(IntegrationServices::Services::Freddy::Advice).to receive(:new).with(params: anything, payload: anything).and_return(double('Advice', call: 'success'))
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
        message_received = IntegrationServices::Services::ServiceBot::EventHandlers::Msteams::MessageReceived.new({ params: group_params(is_bot_mentioned: true), application: create_msteams_installation(ml_suggestions: true) }.with_indifferent_access)
        message_received.call
        expect(message_received.send(:payload).dig(:channel_context, :event_type)).to eq(:app_mention)
      end
    end

    context 'when incoming message is not parent message' do
      it 'makes advice call to freddy' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
        expect(IntegrationServices::Services::Freddy::Advice).to receive(:new).with(params: anything, payload: anything).once.and_return(double('Advice', call: 'success'))
        IntegrationServices::Services::ServiceBot::EventHandlers::Msteams::MessageReceived.new({ params: group_params(is_bot_mentioned: false, markdown_text: '<FC_REALM_USER_ID: 643b662a-14e2-4ed7-8cad-67144ea3467d> <FC_USER_GROUP_NAME: Team Group>', text: 'hi', channel_message_id: '1687839223677'), application: create_msteams_installation(ml_suggestions: true) }.with_indifferent_access).call
      end
    end
  end

  context 'when conversational_support_in_msteams_channel flag is not enabled and scope is GROUP' do
    context 'when service bot is not mentioned' do
      it 'return event as app_mentioned' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(false)
        allow(IntegrationServices::Services::Freddy::Advice).to receive(:new).with(params: anything, payload: anything).and_return(double('Advice', call: 'success'))
        message_received = IntegrationServices::Services::ServiceBot::EventHandlers::Msteams::MessageReceived.new({ params: group_params, application: create_msteams_installation(ml_suggestions: true) }.with_indifferent_access)
        message_received.call
        expect(message_received.send(:payload).dig(:channel_context, :event_type)).to eq(:app_mention)
      end
    end

    context 'when service bot is mentioned' do
      it 'return event as app_mention' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(false)
        allow(IntegrationServices::Services::Freddy::Advice).to receive(:new).with(params: anything, payload: anything).and_return(double('Advice', call: 'success'))
        message_received = IntegrationServices::Services::ServiceBot::EventHandlers::Msteams::MessageReceived.new({ params: group_params(is_bot_mentioned: true), application: create_msteams_installation(ml_suggestions: true) }.with_indifferent_access)
        message_received.call
        expect(message_received.send(:payload).dig(:channel_context, :event_type)).to eq(:app_mention)
      end
    end

    context 'when other bot is only mentioned' do
      it 'skips advice call and message is dropped' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
        expect(IntegrationServices::Services::Freddy::Advice).to receive(:new).with(params: anything, payload: anything).never
        IntegrationServices::Services::ServiceBot::EventHandlers::Msteams::MessageReceived.new({ params: group_params(is_bot_mentioned: false, markdown_text: '<FC_OTHER_BOT_NAME:Calendar bot> hello', text: 'hi'), application: create_msteams_installation(ml_suggestions: true) }.with_indifferent_access).call
      end
    end

    context 'when only a user is mentioned' do
      it 'skips advice call and message is dropped' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
        expect(IntegrationServices::Services::Freddy::Advice).to receive(:new).with(params: anything, payload: anything).never
        IntegrationServices::Services::ServiceBot::EventHandlers::Msteams::MessageReceived.new({ params: group_params(is_bot_mentioned: false, markdown_text: '<FC_REALM_USER_ID: 643b662a-14e2-4ed7-8cad-67144ea3467d>', text: 'hi'), application: create_msteams_installation(ml_suggestions: true) }.with_indifferent_access).call
      end
    end

    context 'when service bot and user are mentioned' do
      it 'makes advice call to freddy' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
        expect(IntegrationServices::Services::Freddy::Advice).to receive(:new).with(params: anything, payload: anything).once.and_return(double('Advice', call: 'success'))
        IntegrationServices::Services::ServiceBot::EventHandlers::Msteams::MessageReceived.new({ params: group_params(is_bot_mentioned: true, markdown_text: '<FC_REALM_USER_ID: 643b662a-14e2-4ed7-8cad-67144ea3467d>', text: 'hi'), application: create_msteams_installation(ml_suggestions: true) }.with_indifferent_access).call
      end
    end

    context 'when service bot and other bot are mentioned' do
      it 'makes advice call to freddy' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
        expect(IntegrationServices::Services::Freddy::Advice).to receive(:new).with(params: anything, payload: anything).once.and_return(double('Advice', call: 'success'))
        IntegrationServices::Services::ServiceBot::EventHandlers::Msteams::MessageReceived.new({ params: group_params(is_bot_mentioned: true, markdown_text: '<FC_OTHER_BOT_NAME: Calendar bot>', text: 'hi'), application: create_msteams_installation(ml_suggestions: true) }.with_indifferent_access).call
      end
    end

    context 'when user and the channel both are mentioned' do
      it 'makes advice call to freddy' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
        expect(IntegrationServices::Services::Freddy::Advice).to receive(:new).with(params: anything, payload: anything).once.and_return(double('Advice', call: 'success'))
        IntegrationServices::Services::ServiceBot::EventHandlers::Msteams::MessageReceived.new({ params: group_params(is_bot_mentioned: false, markdown_text: '<FC_REALM_USER_ID: 643b662a-14e2-4ed7-8cad-67144ea3467d> <FC_TEAM_OR_GROUP_NAME: General Channel>', text: 'hi'), application: create_msteams_installation(ml_suggestions: true) }.with_indifferent_access).call
      end
    end

    context 'when user and user group both are mentioned' do
      it 'makes advice call to freddy' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
        expect(IntegrationServices::Services::Freddy::Advice).to receive(:new).with(params: anything, payload: anything).once.and_return(double('Advice', call: 'success'))
        IntegrationServices::Services::ServiceBot::EventHandlers::Msteams::MessageReceived.new({ params: group_params(is_bot_mentioned: false, markdown_text: '<FC_REALM_USER_ID: 643b662a-14e2-4ed7-8cad-67144ea3467d> <FC_USER_GROUP_NAME: Team Group>', text: 'hi'), application: create_msteams_installation(ml_suggestions: true) }.with_indifferent_access).call
      end
    end

    context 'when incoming message is not parent message' do
      it 'skips advice call to freddy and message is dropped' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(false)
        expect(IntegrationServices::Services::Freddy::Advice).to receive(:new).with(params: anything, payload: anything).never
        IntegrationServices::Services::ServiceBot::EventHandlers::Msteams::MessageReceived.new({ params: group_params(is_bot_mentioned: false, markdown_text: '<FC_REALM_USER_ID: 643b662a-14e2-4ed7-8cad-67144ea3467d> <FC_USER_GROUP_NAME: Team Group>', text: 'hi', channel_message_id: '1687839223677'), application: create_msteams_installation(ml_suggestions: true) }.with_indifferent_access).call
      end
    end

    context 'when slack_dm_thread_support flag is enabled' do
      it 'adds is_parent_message in the group scope channel context' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(true)
        expect(IntegrationServices::Services::Freddy::Advice).to receive(:new).with(params: anything, payload: anything).and_return(double('Advice', call: 'success')).once
        message_received = IntegrationServices::Services::ServiceBot::EventHandlers::Msteams::MessageReceived.new({ params: group_params(is_bot_mentioned: false, markdown_text: '<FC_REALM_USER_ID: 643b662a-14e2-4ed7-8cad-67144ea3467d> <FC_USER_GROUP_NAME: Team Group>', text: 'hi'), application: create_msteams_installation(ml_suggestions: true) }.with_indifferent_access)
        message_received.call
        expect(message_received.send(:payload).dig(:intent_preferences, :threaded_conversations_enabled)).to be true
        # Threading fields live on group_channel_context; channel_context does not merge that hash into the returned hash.
        expect(message_received.send(:group_channel_context)[:is_parent_message]).to be true
      end
    end

    context 'when slack_dm_thread_support flag is not enabled' do
      it 'is_parent_message is not added in the group scope channel context' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(false)
        expect(IntegrationServices::Services::Freddy::Advice).to receive(:new).with(params: anything, payload: anything).and_return(double('Advice', call: 'success')).once
        message_received = IntegrationServices::Services::ServiceBot::EventHandlers::Msteams::MessageReceived.new({ params: group_params(is_bot_mentioned: false, markdown_text: '<FC_REALM_USER_ID: 643b662a-14e2-4ed7-8cad-67144ea3467d> <FC_USER_GROUP_NAME: Team Group>', text: 'hi'), application: create_msteams_installation(ml_suggestions: true) }.with_indifferent_access)
        message_received.call
        expect(message_received.send(:payload).dig(:intent_preferences, :threaded_conversations_enabled)).to be false
        expect(message_received.send(:payload).dig(:channel_context, :is_parent_message)).to be nil
      end
    end
  end

  context 'When msteams_v2_account? is disabled' do
    it 'it should take profile unique id' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(false)
      params = dm_params
      params[:app_users].first[:profile][:profile_unique_id] = "v2email"
      message_received = IntegrationServices::Services::ServiceBot::EventHandlers::Msteams::MessageReceived.new({ params: params, application: create_msteams_installation(ml_suggestions: true) }.with_indifferent_access)
      expect(message_received.send(:user_email)).to eq('v2email')
    end
  end

  context 'When msteams_v2_account? is enabled' do
    it 'it should take current user email' do
      user = add_new_user(@account).make_current
      allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(true)
      params = dm_params
      params[:app_users].first[:profile][:profile_unique_id] = "v2email"
      message_received = IntegrationServices::Services::ServiceBot::EventHandlers::Msteams::MessageReceived.new({ params: params, application: create_msteams_installation(ml_suggestions: true) }.with_indifferent_access)
      expect(message_received.send(:user_email)).to eq(user.email)
    end
  end

  context 'when va_summarize_enabled is enabled' do
    it 'includes metered_session_id in the payload' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow(BaseRedis).to receive(:get_key).and_return('sample_session_id')
      message_received = IntegrationServices::Services::ServiceBot::EventHandlers::Msteams::MessageReceived.new({ params: dm_params, application: create_msteams_installation(ml_suggestions: true) }.with_indifferent_access).send(:advice_payload)
      expect(message_received[:metered_session_id]).to eq('sample_session_id')
    end
  end

  context 'when multi modal support is enabled' do
    it 'adds query_text_with_attachments and attachments in the payload' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:mee_multi_modal_support?).and_return(true)
      message_received = IntegrationServices::Services::ServiceBot::EventHandlers::Msteams::MessageReceived.new({ params: dm_params, application: create_msteams_installation(ml_suggestions: true) }.with_indifferent_access)
      payload = message_received.send(:advice_payload)
      expect(payload[:query_text_with_attachments]).to eq('VPN Issues')
      expect(payload[:attachments]).to eq([{"file_name" => "sample.txt", "file_size" => 0, "id" => "123", "url" => "https://freshchannel-testing.s3.amazonaws.com"}])
    end
  end

  context 'when group chat matches GROUP_COMMANDS (delegates to GroupChannelMessageHandler)' do
    before do
      @agent.make_current
    end

    it 'invokes GroupChannelMessageHandler so MS Teams associate / dissociate / ticket fetch commands do not hit Freddy or A3' do
      application = create_msteams_installation(ml_suggestions: true)
      expect(ServiceBot::Message::Msteams::GroupChannelMessageHandler).to receive(:new).with(
        hash_including(params: kind_of(Hash), query_text: satisfy { |q| q.casecmp?('associate') })
      ).and_call_original
      expect(IntegrationServices::Services::Freddy::Advice).not_to receive(:new)
      expect(IntegrationServices::Services::A3::Advice).not_to receive(:new)

      described_class.new({ params: group_params, application: application }.with_indifferent_access).call
    end

    it 'routes case-insensitive commands such as DISSOCIATE through GroupChannelMessageHandler' do
      application = create_msteams_installation(ml_suggestions: true)
      expect(ServiceBot::Message::Msteams::GroupChannelMessageHandler).to receive(:new).with(
        hash_including(query_text: satisfy { |q| q.casecmp?('dissociate') })
      ).and_call_original

      params = group_params(text: 'DISSOCIATE', markdown_text: 'DISSOCIATE')
      described_class.new({ params: params, application: application }.with_indifferent_access).call
    end
  end

  context 'when chat_ai_agent_studio is enabled (A3 path)' do
    let(:ai_agent) do
      double('AiAgent', agent_id: 100, additional_properties: { agent_variant_id: 'variant-ms-1' })
    end
    let(:channel_mapping) { double('AiAgentChannelMapping', ai_agent: ai_agent) }

    before do
      allow_any_instance_of(Account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
      allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?).and_return(true)
      allow_any_instance_of(described_class).to receive(:chat_ai_agent_deployed_in_account_level?).and_return(true)
      allow(AiAgentChannelMapping).to receive(:active_agent_channel_instance_mapping_from_cache)
        .with(@account.id, 'MS_TEAMS', 'abe92291-f109-4e88-9d54-2259bb87bd6c')
        .and_return(channel_mapping)
      allow(BaseRedis).to receive(:key_exists?).and_return(false)
    end

    it 'runs handle_session then AdvicePayloadBuilder and A3 Advice when an agent is mapped to the workspace' do
      @agent.make_current
      application = create_msteams_installation(ml_suggestions: true)

      # Avoid VA session debit side effects (Freshpipe) so the example only asserts the A3 path.
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
      allow(FreshpipeServices::PushToCentral).to receive(:new).with(:central_v2).and_return(double(perform: true))

      payload_builder = double('AdvicePayloadBuilder')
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
      allow(payload_builder).to receive(:build).and_return('{"a3":"msteams"}')

      a3_advice = double('A3::Advice')
      expect(IntegrationServices::Services::A3::Advice)
        .to receive(:new)
        .with(payload: '{"a3":"msteams"}')
        .and_return(a3_advice)
      expect(a3_advice).to receive(:call).and_return('a3-ms-teams')

      result = described_class.new({ params: dm_params, application: application }.with_indifferent_access).call
      expect(result).to eq('a3-ms-teams')
    end

    it 'returns early without invoking A3 when THREAD_OTHER_USER_INVOLVED is set' do
      @agent.make_current
      application = create_msteams_installation(ml_suggestions: true)
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
      allow(FreshpipeServices::PushToCentral).to receive(:new).with(:central_v2).and_return(double(perform: true))

      handler = described_class.new({ params: dm_params, application: application }.with_indifferent_access)
      conv_id = handler.send(:conversation_id)
      other_key = Itil::RedisKeys::THREAD_OTHER_USER_INVOLVED % { account_id: @account.id, conversation_id: conv_id.to_s }
      allow(BaseRedis).to receive(:key_exists?) do |key|
        key.to_s == other_key.to_s
      end

      expect(IntegrationServices::Services::A3::Advice).not_to receive(:new)
      expect(handler.call).to be_nil
    end

    it 'returns early without invoking A3 when VA scope-switch metadata exists in Redis' do
      @agent.make_current
      application = create_msteams_installation(ml_suggestions: true)
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
      allow(FreshpipeServices::PushToCentral).to receive(:new).with(:central_v2).and_return(double(perform: true))

      handler = described_class.new({ params: dm_params, application: application }.with_indifferent_access)
      conv_id = handler.send(:conversation_id)
      scope_key = Redis::RedisKeys::VA_SCOPE_SWITCH % { account_id: Account.current, conversation_id: conv_id.to_s }
      allow(BaseRedis).to receive(:key_exists?) do |key|
        key.to_s == scope_key.to_s
      end

      expect(IntegrationServices::Services::A3::Advice).not_to receive(:new)
      expect(handler.call).to be_nil
    end

    it 'calls notify_va_not_configured when no agent is deployed (DM scope enqueues notification)' do
      allow(AiAgentChannelMapping).to receive(:active_agent_channel_instance_mapping_from_cache)
        .with(@account.id, 'MS_TEAMS', 'abe92291-f109-4e88-9d54-2259bb87bd6c')
        .and_return(nil)

      Sidekiq::Testing.fake! do
        Sidekiq::Worker.clear_all
        @agent.make_current
        application = create_msteams_installation(ml_suggestions: true)
        described_class.new({ params: dm_params, application: application }.with_indifferent_access).call
        expect(Sidekiq::Queues.jobs_by_worker['ServiceBot::Message::NotificationsWorker'].size).to eq(1)
      end
    end
  end

  it 'delegates query_text to sanitized_query_text for A3 and Freddy payloads' do
    @agent.make_current
    application = create_msteams_installation(ml_suggestions: true)
    handler = described_class.new({ params: dm_params, application: application }.with_indifferent_access)
    expect(handler.send(:query_text)).to eq(handler.send(:sanitized_query_text))
  end

  describe '#product_ticket_id' do
    it 'uses channel_thread_id when present (group scope)' do
      @agent.make_current
      application = create_msteams_installation(ml_suggestions: true)
      params = group_params.deep_merge(
        'channel_thread_id' => 'thread-aaa',
        'channel_message_id' => 'msg-bbb'
      ).with_indifferent_access
      handler = described_class.new({ params: params, application: application }.with_indifferent_access)
      expect(handler.send(:group_source?)).to be true
      expect(handler.send(:product_ticket_id)).to eq('thread-aaa')
    end

    it 'falls back to channel_message_id when channel_thread_id is blank (group scope)' do
      @agent.make_current
      application = create_msteams_installation(ml_suggestions: true)
      params = group_params.except('channel_thread_id').merge('channel_message_id' => 'msg-only').with_indifferent_access
      handler = described_class.new({ params: params, application: application }.with_indifferent_access)
      expect(handler.send(:product_ticket_id)).to eq('msg-only')
    end

    it 'uses Account.current id and User.current id (DM scope)' do
      @agent.make_current
      application = create_msteams_installation(ml_suggestions: true)
      handler = described_class.new({ params: dm_params, application: application }.with_indifferent_access)
      expect(handler.send(:group_source?)).to be false
      expect(handler.send(:product_ticket_id)).to eq("#{Account.current.id}_#{User.current.id}")
    end
  end

  context 'branch coverage (payload & routing edges)' do
    it 'includes ext_conversation_type and ext_conversation_id on channel_context' do
      @agent.make_current
      application = create_msteams_installation(ml_suggestions: true)
      params = dm_params.merge('ext_conversation_type' => 'MEETING_CHAT', 'ext_conversation_id' => '19:meet-ext@thread.tacv2')
      ctx = described_class.new({ params: params, application: application }.with_indifferent_access).send(:channel_context)
      expect(ctx[:ext_conversation_type]).to eq('MEETING_CHAT')
      expect(ctx[:ext_conversation_id]).to eq('19:meet-ext@thread.tacv2')
    end

    it 'sets contains_attachment when message has attachments and chatgpt is enabled' do
      @agent.make_current
      allow_any_instance_of(Account).to receive_messages(
        virtual_agent_with_esm?: true,
        va_summarize_enabled?: true,
        conversational_support_in_msteams_channel?: true
      )
      application = create_msteams_installation(ml_suggestions: true)
      params = dm_params.deep_merge(
        'message' => { 'attachments' => [{ 'file_name' => 'a.png', 'id' => '1' }], 'content' => dm_params['message']['content'] }
      )
      prefs = described_class.new({ params: params, application: application }.with_indifferent_access).send(:payload)[:intent_preferences]
      expect(prefs[:contains_attachment]).to be(true)
    end

    it 'enables group_scope_multiturn when group scope, V2 account, and chatgpt path are active' do
      @agent.make_current
      allow_any_instance_of(Account).to receive_messages(
        virtual_agent_with_esm?: true,
        va_summarize_enabled?: true,
        msteams_v2_account?: true,
        conversational_support_in_msteams_channel?: true
      )
      application = create_msteams_installation(ml_suggestions: true)
      params = group_params(is_bot_mentioned: false, markdown_text: 'hi', text: 'help')
      prefs = described_class.new({ params: params, application: application }.with_indifferent_access).send(:payload)[:intent_preferences]
      expect(prefs[:group_scope_multiturn_enabled]).to be(true)
      expect(prefs[:coversational_form_fill]).to be(true)
    end

    it 'enables threaded_conversations from agent studio when Slack DM thread support is off' do
      @agent.make_current
      allow_any_instance_of(Account).to receive_messages(
        chat_ai_agent_studio_enabled?: true,
        slack_dm_thread_support?: false,
        va_summarize_enabled?: true
      )
      allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?).and_return(true)
      application = create_msteams_installation(ml_suggestions: true)
      handler = described_class.new({ params: dm_params, application: application }.with_indifferent_access)
      allow(handler).to receive(:chat_ai_agent_deployed_in_account_level?).and_return(true)
      threaded = handler.send(:threaded_conversations?)
      expect(threaded).to be(true)
    end

    it 'omits channel_context intent_preferences (INTENT_PREFERENCES) when Agent Studio is enabled' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
      allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?).and_return(true)
      application = create_msteams_installation(ml_suggestions: true)
      handler = described_class.new({ params: dm_params, application: application }.with_indifferent_access)
      allow(handler).to receive(:chat_ai_agent_deployed_in_account_level?).and_return(true)
      ctx = handler.send(:channel_context)
      expect(ctx).not_to have_key(:intent_preferences)
      expect(ctx[:channel_unique_id]).to eq(dm_params.dig(:client, :channel_unique_id))
    end

    it 'merges is_parent_message false on group_channel_context when thread ids differ and threading is on' do
      @agent.make_current
      allow_any_instance_of(Account).to receive_messages(
        va_summarize_enabled?: true,
        slack_dm_thread_support?: true
      )
      application = create_msteams_installation(ml_suggestions: true)
      params = group_params(
        is_bot_mentioned: false,
        markdown_text: 'reply',
        text: 'reply',
        channel_message_id: 'parent-msg-id'
      ).merge('channel_thread_id' => 'different-thread-id')
      handler = described_class.new({ params: params, application: application }.with_indifferent_access)
      expect(handler.send(:group_channel_context)[:is_parent_message]).to be(false)
    end

    ['reassociate', 'fetch group tickets', 'fetch tickets'].each do |command|
      it "routes GROUP_COMMAND #{command.inspect} through GroupChannelMessageHandler" do
        @agent.make_current
        application = create_msteams_installation(ml_suggestions: true)
        expect(ServiceBot::Message::Msteams::GroupChannelMessageHandler).to receive(:new).with(
          hash_including(query_text: satisfy { |q| q.casecmp?(command) })
        ).and_call_original
        params = group_params(text: command, markdown_text: command)
        described_class.new({ params: params, application: application }.with_indifferent_access).call
      end
    end

    it 'skip_advice? skips group thread when conversational support and agent studio are both off' do
      @agent.make_current
      allow_any_instance_of(Account).to receive_messages(
        conversational_support_in_msteams_channel?: false,
        chat_ai_agent_studio_enabled?: false
      )
      application = create_msteams_installation(ml_suggestions: true)
      expect(IntegrationServices::Services::Freddy::Advice).not_to receive(:new)
      params = group_params(is_bot_mentioned: false, channel_message_id: '1687839223677')
      result = described_class.new({ params: params, application: application }.with_indifferent_access).call
      expect(result).to be_nil
    end

    it 'does not skip the thread gate when only agent studio is enabled (conversational support off)' do
      @agent.make_current
      allow_any_instance_of(Account).to receive_messages(
        conversational_support_in_msteams_channel?: false,
        chat_ai_agent_studio_enabled?: true
      )
      allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?).and_return(true)
      application = create_msteams_installation(ml_suggestions: true)
      params = group_params(is_bot_mentioned: false, markdown_text: 'plain', text: 'plain', channel_message_id: '1687839223677')
      handler = described_class.new({ params: params, application: application }.with_indifferent_access)
      allow(handler).to receive(:chat_ai_agent_deployed_in_account_level?).and_return(true)
      expect(handler.send(:skip_advice?)).to be false
    end
  end

  def create_msteams_installation(ml_suggestions: false)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::Msteams::BotMessenger).to receive(:push_auth_key_to_bot).and_return(:true)
    @account.installed_applications.with_name('msteams').destroy_all
    input_options = { inputs: { 'app_name' => 'msteams', 'tenant_id' => 'abe92291-f109-4e88-9d54-2259bb87bd6c', :channel_id => 7839866231326600314, 'version' => 'V2', 'ml_suggestions' => ml_suggestions } }
    create_installed_applications({ configs: input_options, account_id: @account.id, application_name: 'msteams' })
  end

  context 'Agent Studio A3 parent message detection' do
    let(:ai_agent) do
      double('AiAgent', agent_id: 258957, additional_properties: { agent_variant_id: '269761' })
    end
    let(:channel_mapping) { double('AiAgentChannelMapping', ai_agent: ai_agent) }

    before do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
      allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?).and_return(true)
      allow_any_instance_of(described_class).to receive(:chat_ai_agent_deployed_in_account_level?).and_return(true)
      allow(AiAgentChannelMapping).to receive(:active_agent_channel_instance_mapping_from_cache).and_return(channel_mapping)
    end

    it 'uses ticket_handover_to_ai_agent when MS Teams root post has channel_thread_id equal to channel_message_id' do
      params = group_params(is_bot_mentioned: false, markdown_text: 'leave policy', text: 'leave policy')
      root_id = '1776399123127'
      params[:channel_message_id] = root_id
      params[:channel_thread_id] = root_id
      message_received = IntegrationServices::Services::ServiceBot::EventHandlers::Msteams::MessageReceived.new(
        { params: params, application: create_msteams_installation(ml_suggestions: true) }.with_indifferent_access
      )
      parsed = JSON.parse(message_received.send(:a3_advice_payload))
      expect(parsed['product_trigger_type']).to eq('ticket_handover_to_ai_agent')
    end

    it 'uses note_create for MS Teams thread replies when message id differs from thread id' do
      params = group_params(is_bot_mentioned: false, markdown_text: 'reply', text: 'reply', channel_message_id: '999')
      params[:channel_thread_id] = '1687839223657'
      message_received = IntegrationServices::Services::ServiceBot::EventHandlers::Msteams::MessageReceived.new(
        { params: params, application: create_msteams_installation(ml_suggestions: true) }.with_indifferent_access
      )
      parsed = JSON.parse(message_received.send(:a3_advice_payload))
      expect(parsed['product_trigger_type']).to eq('note_create')
    end
  end
end

# frozen_string_literal: true

require 'spec_helper'
RSpec.describe IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived do

  def input(source: 'DM', markdown_text: '', content_parts: [])
    {
      params: params(source, markdown_text, content_parts),
      request_id: 'bb504a0d-6b7f-4212-926b-5faf0ae71ddd',
      profile_unique_id: 'sample@freshservice.com'
    }.with_indifferent_access
  end

  def params(source, markdown_text, content_parts)
    { 'metadata' => { 'request_tag' => '139c1484-8329-4985-a11c-d7fbf420e44a', 'source' => source }, 'app_users' => [{ 'role' => 1, 'user_id' => 7839866231327280716, 'profile' => { 'is_oauth_done' => 1, 'timezone' => 'Asia/Kolkata', 'bot' => false, 'profile_id' => 7839866231327280357, 'name' => 'Sravan Perumandla', 'is_bot' => false, 'profile_unique_id' => 'sravan.kumar@freshworks.com', 'external_user_id' => 'U04BBFBNMFC' }, 'external_user_id' => '7839866231327280716' }], 'app_user_ids' => [7839866231327280716], 'message' => { 'attachments': [{ 'file_name': 'sample.txt', 'id': '123', 'url': 'https://freshchannel-testing.s3.amazonaws.com', 'file_size': 0}], 'values' => {}, 'content_parts' => content_parts, 'content' => { 'markdown_text' => markdown_text, 'text' => '<@U02420KALA0> printer issues', 'type' => 'TEXT' } }, 'channel_message_id' => '1678343240.534319', 'channel_thread_id' => '1678343240.534319', 'ext_conversation_id' => 'C04G9NQ5NSJ', 'group_id' => 7839866231326668443, 'received_at' => 1678343240974, 'client' => { 'channel_unique_id' => 'ABCD1234', 'account_id' => 940000002, 'account_domain' => 'sravan.freshttl.com', 'account_cname' => '', 'app_version' => '2', 'org_id' => 460350611790661229, 'name' => 'RC_Slack_Stagging', 'owner_application_id' => 3, 'application_id' => 15, 'channel_id' => 7839866231326600794 }, 'event' => 'MESSAGE_RECEIVED', 'region' => 'freshttl.com', 'channel_type' => 'SLACK', 'bundle' => { 'type' => 'None' }, 'request_id' => '139c1484-8329-4985-a11c-d7fbf420e44a', 'version' => 'channel', 'id' => 'slack' }.with_indifferent_access
  end

  # rubocop:enable Style/StringLiterals, Layout/SpaceAroundOperators

  before(:each) do
    allow_any_instance_of(Account).to receive(:chat_ai_agent_studio_enabled?).and_return(false)
    workspace_resource = double('WorkspaceResource', configs: { 'virtual_agent' => true })
    allow(ServiceBot::Slack::WorkspaceResource).to receive(:new).and_return(workspace_resource)
  end

  context 'when virtual agent toggle is enabled' do
    it 'calls advice api' do
      @agent.make_current
      allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
      message_received = IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input(markdown_text: 'query'))
      # stub
      stub_request(:post, "#{MlServiceConfig[:freddy_advice][:base_path]}#{MlServiceConfig[:freddy_advice][:advice_path]}").to_return(body: {}.to_json, status: 200)
      # stub
      expect(message_received.call).to be_truthy
      expect(message_received.call.body).to eq '{}'
    end

    context 'when plan is enterprise' do
      it 'sends intent preferences for hybrid response' do
        @agent.make_current
        allow(Account.current).to receive(:virtual_agent_with_esm?).and_return(true)
        message_received = IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input)
        payload = message_received.send(:payload)
        expect(payload[:intent_preferences][:hybrid_response_enabled]).to be true
        expect(payload[:intent_preferences][:hybrid_response_size]).to eq(10)
      end
    end

    context 'when in lower plan and servicebot_slack_lower_plan is enabled' do
      it 'sends hybrid, smalltalk, articles, service items as false and static actions as true' do
        @agent.make_current
        allow(Account.current).to receive(:virtual_agent_with_esm?).and_return(false)
        message_received = IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input)
        payload = message_received.send(:payload)
        expect(payload[:intent_preferences][:static_actions_enabled]).to be true
        expect(payload[:intent_preferences][:hybrid_response_enabled]).to be false
        expect(payload[:intent_preferences][:smalltalk_enabled]).to be false
        expect(payload[:intent_preferences][:solution_articles_enabled]).to be false
        expect(payload[:intent_preferences][:service_items_enabled]).to be false
      end
    end
  end

  context 'when virtual agent toggle is disabled' do
    context 'when scope is DM' do
      it 'does not call advice api, enqueues VA not configured message' do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          workspace_resource = double('WorkspaceResource', configs: {'inputs' => {'virtual_agent' => false}})
          allow(ServiceBot::Slack::WorkspaceResource).to receive(:new).and_return(workspace_resource)
          @agent.make_current
          allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
          expect_any_instance_of(IntegrationServices::Services::Freddy::Advice).to receive(:call).never
          allow_any_instance_of(IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived).to receive(:virtual_agent_enabled?).and_return(false)
          IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input).call
          expect(Sidekiq::Queues.jobs_by_worker['ServiceBot::Message::NotificationsWorker'].size).to eq(1)
        end
      end
    end

    context 'when scope is GROUP' do
      it 'does not call advice api, does not enqueues VA not configured message' do
        workspace_resource = double('WorkspaceResource', configs: {'inputs' => {'virtual_agent' => false}})
        allow(ServiceBot::Slack::WorkspaceResource).to receive(:new).and_return(workspace_resource)
        @agent.make_current
        allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
        allow(Account.current).to receive(:multiturn_support_in_slack_channel?).and_return(true)
        expect_any_instance_of(IntegrationServices::Services::Freddy::Advice).to receive(:call).never
        IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input(source: 'GROUP')).call
        expect(SidekiqWorker).not_to receive(:enqueue).with(ServiceBot::Message::NotificationsWorker)
      end
    end

    context 'when scope is GROUP' do
      it 'skips advice api call, should not enqueue VA not configured error' do
        slack_app = double('Integrations::InstalledApplication', configs: {'inputs' => {'virtual_agent' => false}})
        allow(Account.current).to receive(:slack_app).and_return(slack_app)
        @agent.make_current
        expect_any_instance_of(IntegrationServices::Services::Freddy::Advice).to receive(:call).never
        IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input(source: 'GROUP')).call
        expect(Sidekiq::Queues.jobs_by_worker['ServiceBot::Message::NotificationsWorker'].size).to eq(0)
      end
    end
  end

  context 'when scope is GROUP' do
    context 'when bot is mentioned in query' do
      it 'skips freddy advise call' do
        @agent.make_current
        expect_any_instance_of(IntegrationServices::Services::Freddy::Advice).to receive(:call).never
        message_received = IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input(source: 'PUBLIC', markdown_text: 'VPN Issues <FC_BOT:USERVICEBOT> '))
        message_received.call
      end
    end

    context 'when group is mentioned in query' do
      it 'calls freddy advise api' do
        @agent.make_current
        allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
        allow(Account.current).to receive(:multiturn_support_in_slack_channel?).and_return(true)
        expect_any_instance_of(IntegrationServices::Services::Freddy::Advice).to receive(:call).exactly(1).times
        message_received = IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input(source: 'PUBLIC', markdown_text: 'VPN Issues <FC_EMAIL:sample@freshservice.com> <FC_GROUP:USERVICEBOT> '))
        message_received.call
      end
    end

    context 'when va_summarized is disabled' do
      it 'skips thread response when multiturn, summarize, and Agent Studio are all off' do
        @agent.make_current
        allow(Account.current).to receive(:multiturn_support_in_slack_channel?).and_return(false)
        allow(Account.current).to receive(:va_summarize_enabled?).and_return(false)
        allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(false)
        message_received = IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input(source: 'PUBLIC', markdown_text: 'VPN Issues <FC_EMAIL:sample@freshservice.com> <FC_GROUP:USERVICEBOT> '))
        output = message_received.call
        expect(output).to eq(nil)
      end
    end

    context 'when only user is mentioned in query' do
      it 'skips freddy advise call' do
        @agent.make_current
        expect_any_instance_of(IntegrationServices::Services::Freddy::Advice).to receive(:call).never
        message_received = IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input(source: 'PRIVATE', markdown_text: 'VPN Issues <FC_EMAIL:sample@freshservice.com> '))
        message_received.call
      end
    end

    context 'when query contains only other bot mentions' do
      it 'skips freddy advise call' do
        @agent.make_current
        expect_any_instance_of(IntegrationServices::Services::Freddy::Advice).to receive(:call).never
        message_received = IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input(source: 'PUBLIC', markdown_text: 'VPN Issues <FC_OTHER_BOT:U3UOTHERBOT>'))
        message_received.call
      end
    end

    context 'when query contains bot mentions and other mentions' do
      it 'skips freddy advise call' do
        @agent.make_current
        expect_any_instance_of(IntegrationServices::Services::Freddy::Advice).to receive(:call).never
        message_received = IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input(source: 'PUBLIC', markdown_text: 'VPN Issues <FC_OTHER_BOT:U3UOTHERBOT> <FC_GROUP:U3UOTHERBOT>'))
        message_received.call
      end
    end

    context 'when query contains user mentions along with group mentions' do
      it 'calls freddy advise api, sends hybrid intent preferences to true and small talk, static_actions_intent to false' do
        @agent.make_current
        allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
        allow(Account.current).to receive(:multiturn_support_in_slack_channel?).and_return(true)
        expect_any_instance_of(IntegrationServices::Services::Freddy::Advice).to receive(:call).exactly(1).times
        message_received = IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input(source: 'PUBLIC', markdown_text: 'VPN Issues <FC_EMAIL:sample@freshservice.com> <FC_GROUP:U3UOTHERBOT>'))
        message_received.call
        payload = message_received.send(:payload)
        expect(payload[:intent_preferences][:hybrid_response_enabled]).to be true
        expect(payload[:intent_preferences][:hybrid_response_size]).to eq(10)
        expect(payload[:intent_preferences][:smalltalk_enabled]).to be true
        expect(payload[:intent_preferences][:static_actions_enabled]).to be true
      end
    end

    context 'when query does not contains any mentions' do
      it 'calls freddy advise api and sends group channel context' do
        @agent.make_current
        allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
        allow(Account.current).to receive(:multiturn_support_in_slack_channel?).and_return(true)
        expect_any_instance_of(IntegrationServices::Services::Freddy::Advice).to receive(:call).exactly(1).times
        message_received = IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input(source: 'PUBLIC', markdown_text: 'VPN Issues'))
        message_received.call
        payload = message_received.send(:payload)
        expect(payload[:channel_context][:channel_message_id]).to be_truthy
        expect(payload[:channel_context][:channel_thread_id]).to be_truthy
        expect(payload[:channel_context][:group_id]).to be_truthy
      end
    end
  end

  context 'when scope is DM' do
    context 'when bot is mentioned in query' do
      it 'calls freddy advise api' do
        @agent.make_current
        allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
        expect_any_instance_of(IntegrationServices::Services::Freddy::Advice).to receive(:call).once
        message_received = IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input(source: 'DM', markdown_text: 'VPN Issues <FC_BOT:USERVICEBOT> '))
        message_received.call
        payload = message_received.send(:payload)
        expect(payload[:intent_preferences][:hybrid_response_enabled]).to be true
        expect(payload[:intent_preferences][:hybrid_response_size]).to eq(10)
        expect(payload[:intent_preferences][:smalltalk_enabled]).to be true
        expect(payload[:intent_preferences][:static_actions_enabled]).to be true
        expect(payload[:channel_context][:channel_message_id]).to be_falsey
        expect(payload[:channel_context][:channel_thread_id]).to be_falsey
        expect(payload[:channel_context][:realm_workspace_id]).to eq('ABCD1234')
        expect(payload[:channel_context][:group_id]).to be_falsey
      end
    end
  end

  it 'removes the mentions info from markdown text' do
    @agent.make_current
    message_received = IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input(markdown_text: 'VPN Issues <FC_EMAIL:sample@freshservice.com> <FC_BOT:U049W5Q5P2T> <FC_SM:HERE> <FC_SM:CHANNEL> [https://sample.com/](https://sample.com/) [sample@freshservice.com](mailto:sample@freshservice.com) '))
    stripped_query_text = message_received.send(:query_text)
    expect(stripped_query_text).to eq('VPN Issues [https://sample.com/](https://sample.com/) [sample@freshservice.com](mailto:sample@freshservice.com)')
  end

  it 'returns nil when markdown text is not present' do
    @agent.make_current
    message_received = IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input(markdown_text: nil))
    stripped_query_text = message_received.send(:query_text)
    expect(stripped_query_text).to be_nil
  end

  context 'when chatgpt flag is enabled' do
    it 'sends servicebot_chatgpt flag as true' do
      @agent.make_current
      allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
      app_mention = IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input)
      payload = app_mention.send(:payload)
      expect(payload[:intent_preferences][:chatgpt_enabled]).to be true
    end

    context 'when conversational_support_in_slack_channel flag is enabled' do
      context 'when a message is initiated from group scope' do
        it 'sends chatgpt_enabled as true and coversational_form_fill as true' do
          @agent.make_current
          allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
          allow(Account.current).to receive(:conversational_support_in_slack_channel?).and_return(true)
          app_mention = IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input(source: 'PUBLIC', markdown_text: 'VPN Issues'))
          payload = app_mention.send(:payload)
          expect(payload[:intent_preferences][:chatgpt_enabled]).to be true
          expect(payload[:intent_preferences][:coversational_form_fill]).to be true
        end
      end
    end

    context 'when conversational_support_in_slack_channel flag is disabled' do
      context 'when a message is initiated from group scope' do
        it 'sends va_summarize is false and coversational_form_fill as false' do
          @agent.make_current
          allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
          allow(Account.current).to receive(:conversational_support_in_slack_channel?).and_return(false)
          app_mention = IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input(source: 'PUBLIC', markdown_text: 'VPN Issues'))
          payload = app_mention.send(:payload)
          expect(payload[:intent_preferences][:chatgpt_enabled]).to be false
          expect(payload[:intent_preferences][:coversational_form_fill]).to be false
        end
      end
    end

    context 'when multiturn_support_in_slack_channel flag is enabled' do
      context 'when a message is initiated from group scope' do
        it 'sets group_scope_multiturn_enabled as true' do
          @agent.make_current
          allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
          allow(Account.current).to receive(:multiturn_support_in_slack_channel?).and_return(true)
          allow(Account.current).to receive(:conversational_support_in_slack_channel?).and_return(true)
          app_mention = IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input(source: 'PUBLIC', markdown_text: 'VPN Issues'))
          payload = app_mention.send(:payload)
          expect(payload[:intent_preferences][:group_scope_multiturn_enabled]).to be true
        end
      end

      context 'when a message is initiated from DM scope' do
        it 'sets group_scope_multiturn_enabled as false' do
          @agent.make_current
          allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
          allow(Account.current).to receive(:multiturn_support_in_slack_channel?).and_return(true)
          app_mention = IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input(source: 'DM', markdown_text: 'VPN Issues'))
          payload = app_mention.send(:payload)
          expect(payload[:intent_preferences][:group_scope_multiturn_enabled]).to be false
        end
      end

      context 'when incoming message is not parent message' do
        it 'makes freddy advise call' do
          @agent.make_current
          allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
          allow(Account.current).to receive(:multiturn_support_in_slack_channel?).and_return(true)
          expect(IntegrationServices::Services::Freddy::Advice).to receive(:new).with(params: anything, payload: anything).once.and_return(double('Advice', call: 'success'))
          message_received = IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input(source: 'PUBLIC', markdown_text: 'VPN Issues <FC_EMAIL:sample@freshservice.com> <FC_GROUP:USERVICEBOT> '))
          message_received.call
        end
      end
    end

    context 'when multiturn_support_in_slack_channel flag is not enabled' do
      context 'when a message is initiated from group scope' do
        it 'sets group_scope_multiturn_enabled as false' do
          @agent.make_current
          allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
          allow(Account.current).to receive(:multiturn_support_in_slack_channel?).and_return(false)
          app_mention = IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input(source: 'PUBLIC', markdown_text: 'VPN Issues'))
          payload = app_mention.send(:payload)
          expect(payload[:intent_preferences][:group_scope_multiturn_enabled]).to be false
        end
      end

      context 'when incoming message is not parent message' do
        it 'skips freddy advise call' do
          @agent.make_current
          allow(Account.current).to receive(:multiturn_support_in_slack_channel?).and_return(false)
          expect(IntegrationServices::Services::Freddy::Advice).to receive(:new).with(params: anything, payload: anything).never
          message_received = IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input(source: 'PUBLIC', markdown_text: 'VPN Issues <FC_BOT:USERVICEBOT> ').merge(channel_thread_id: '123456'))
          message_received.call
        end
      end
    end

    describe '#slack_dm_thread_support' do
      context 'when va_summarize_enabled and slack_dm_thread_support are true' do
        it 'sets advise context with dm_thread_id from channel messageId/thread_id' do
          slack_dm_thread = described_class.new(input(source: 'PUBLIC', markdown_text: 'VPN Issues'))
          allow(Account.current).to receive_messages(va_summarize_enabled?: true, slack_dm_thread_support?: true)
          expect(slack_dm_thread.send(:dm_thread_id)).to eq('1678343240.534319')
        end
      end

      context 'when va_summarize_enabled and slack_dm_thread_support are false' do
        it 'sets dm_thread to nil value in advise channel context payload' do
          slack_dm_thread = described_class.new(input(source: 'PUBLIC', markdown_text: 'VPN Issues'))
          allow(Account.current).to receive_messages(va_summarize_enabled?: false, slack_dm_thread_support?: false)
          expect(slack_dm_thread.send(:dm_thread_id)).to eq(nil)
        end
      end
    end

    context 'when attachment is present in the user query' do
      it 'sets contains_attachment attribute to true' do
        @agent.make_current
        allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
        message_received = IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input(content_parts: [{ 'type' => 'ATTACHMENT' }]))
        payload = message_received.send(:payload)
        expect(payload[:intent_preferences][:contains_attachment]).to be true
      end
    end

    context 'when attachment is not present in the user query' do
      it 'sets contains_attachment attribute to false' do
        @agent.make_current
        allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
        message_received = IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input)
        payload = message_received.send(:payload)
        expect(payload[:intent_preferences][:contains_attachment]).to be false
      end
    end

    context 'when va_summarize_enabled is enabled' do
      it 'includes metered_session_id in the payload' do
        @agent.make_current
        allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
        allow(BaseRedis).to receive(:get_key).and_return('sample_session_id')
        message_received = IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input).send(:advice_payload)
        expect(message_received[:metered_session_id]).to eq('sample_session_id')
      end
    end
  end

  context 'when chatgpt is not enabled' do
    context 'when attachment is present in the user query' do
      it 'sets contains_attachment attribute to false' do
        @agent.make_current
        allow(Account.current).to receive(:va_summarize_enabled?).and_return(false)
        message_received = IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input(content_parts: [{ 'type' => 'ATTACHMENT' }]))
        payload = message_received.send(:payload)
        expect(payload[:intent_preferences][:contains_attachment]).to be false
      end
    end
  end

  context 'when slack_dm_thread_support flag is enabled' do
    it 'adds is_parent_message in the channel context' do
      @agent.make_current
      allow(Account.current).to receive(:slack_dm_thread_support?).and_return(true)
      allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
      message_received = IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input)
      payload = message_received.send(:payload)
      expect(payload[:channel_context][:is_parent_message]).to be false
    end
  end

  context 'when slack_dm_thread_support flag is not enabled' do
    it 'is_parent_message is not added in the channel context' do
      @agent.make_current
      allow(Account.current).to receive(:slack_dm_thread_support?).and_return(false)
      allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
      message_received = IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input)
      payload = message_received.send(:payload)
      expect(payload[:channel_context][:is_parent_message]).to be nil
    end
  end

  context 'when validating channel_context' do
    it 'includes channel_name' do
      slack_app = double('Integrations::InstalledApplication', configs: {'inputs' => {'virtual_agent' => false}})
      allow(Account.current).to receive(:slack_app).and_return(slack_app)
      @agent.make_current
      allow_any_instance_of(ServiceBot::Slack::ChannelName).to receive(:call).and_return('sample group')
      payload = IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input(source: 'GROUP')).send(:payload)
      expect(payload[:channel_context][:channel_name]).to eq('sample group')
    end
  end

  context 'when va_ticket_reply? is satisfied (DM thread tied to a ticket)' do
    before do
      allow_any_instance_of(Account).to receive_messages(slack_dm_thread_support?: true, va_summarize_enabled?: true, chat_ai_agent_studio_enabled?: false)
      relation = double('servicebot_threads_relation')
      allow_any_instance_of(Account).to receive(:servicebot_threads).and_return(relation)
      allow(relation).to receive(:non_auto_ticket).and_return(relation)
      allow(relation).to receive(:where).and_return(relation)
      allow(relation).to receive(:first).and_return(instance_double(ServicebotThread, id: 42))
    end

    it 'delegates to VirtualAgentTicketReply and skips Freddy and Agent Studio branches' do
      @agent.make_current
      ticket_reply = instance_double(ServiceBot::VirtualAgentTicketReply)
      expect(ServiceBot::VirtualAgentTicketReply).to receive(:new).with(hash_including(params: kind_of(Hash))).and_return(ticket_reply)
      expect(ticket_reply).to receive(:call)
      expect(IntegrationServices::Services::Freddy::Advice).not_to receive(:new)
      expect(IntegrationServices::Services::A3::Advice).not_to receive(:new)

      described_class.new(input(source: 'DM', markdown_text: 'ticket reply')).call
    end
  end

  context 'when chat_ai_agent_studio is enabled (A3 path)' do
    let(:ai_agent) { double('AiAgent', agent_id: 100, additional_properties: { agent_variant_id: 'variant-123' }) }
    let(:channel_mapping) { double('AiAgentChannelMapping', ai_agent: ai_agent) }

    before do
      allow_any_instance_of(Account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive_messages(multiturn_support_in_slack_channel?: true, va_summarize_enabled?: true)
      allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?).and_return(true)
      allow_any_instance_of(described_class).to receive(:chat_ai_agent_deployed_in_account_level?).and_return(true)
      allow(AiAgentChannelMapping).to receive(:active_agent_channel_instance_mapping_from_cache)
        .with(@account.id, 'SLACK', 'ABCD1234')
        .and_return(channel_mapping)
      relation = double('servicebot_threads_relation')
      allow_any_instance_of(Account).to receive(:servicebot_threads).and_return(relation)
      allow(relation).to receive(:non_auto_ticket).and_return(relation)
      allow(relation).to receive(:where).and_return(relation)
      allow(relation).to receive(:first).and_return(nil)
    end

    it 'runs handle_session then AdvicePayloadBuilder and A3 Advice when an agent is mapped to the workspace' do
      workspace_resource = double('WorkspaceResource', configs: { 'virtual_agent' => true })
      allow(ServiceBot::Slack::WorkspaceResource).to receive(:new).and_return(workspace_resource)
      @agent.make_current

      payload_builder = instance_double('IntegrationServices::Services::A3::AdvicePayloadBuilder')
      expect(IntegrationServices::Services::A3::AdvicePayloadBuilder)
        .to receive(:new)
        .with(hash_including(params: kind_of(Hash), channel_context: kind_of(Hash)))
        .and_return(payload_builder)
      allow(payload_builder).to receive(:build).and_return('{"payload":"json"}')

      a3_advice = instance_double(IntegrationServices::Services::A3::Advice)
      expect(IntegrationServices::Services::A3::Advice)
        .to receive(:new)
        .with(payload: '{"payload":"json"}')
        .and_return(a3_advice)
      expect(a3_advice).to receive(:call).and_return('a3-ok')

      result = IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input(source: 'PUBLIC', markdown_text: 'VPN Issues')).call
      expect(result).to eq('a3-ok')
    end

    it 'returns early without invoking A3 when THREAD_OTHER_USER_INVOLVED is set for the conversation' do
      workspace_resource = double('WorkspaceResource', configs: { 'virtual_agent' => true })
      allow(ServiceBot::Slack::WorkspaceResource).to receive(:new).and_return(workspace_resource)
      @agent.make_current

      sample = input(source: 'PUBLIC', markdown_text: 'VPN Issues')
      conv_id = sample[:params][:channel_thread_id].presence || sample[:params][:channel_message_id]
      other_key = Itil::RedisKeys::THREAD_OTHER_USER_INVOLVED % { account_id: @account.id, conversation_id: conv_id.to_s }
      allow(BaseRedis).to receive(:key_exists?) do |key|
        key.to_s == other_key.to_s
      end

      expect(IntegrationServices::Services::A3::Advice).not_to receive(:new)
      expect(IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(sample).call).to be_nil
    end

    it 'returns early without invoking A3 when VA scope-switch metadata exists in Redis' do
      workspace_resource = double('WorkspaceResource', configs: { 'virtual_agent' => true })
      allow(ServiceBot::Slack::WorkspaceResource).to receive(:new).and_return(workspace_resource)
      @agent.make_current

      sample = input(source: 'PUBLIC', markdown_text: 'VPN Issues')
      conv_id = sample[:params][:channel_thread_id].presence || sample[:params][:channel_message_id]
      scope_key = Redis::RedisKeys::VA_SCOPE_SWITCH % { account_id: Account.current, conversation_id: conv_id.to_s }
      allow(BaseRedis).to receive(:key_exists?) do |key|
        key.to_s == scope_key.to_s
      end

      expect(IntegrationServices::Services::A3::Advice).not_to receive(:new)
      expect(IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(sample).call).to be_nil
    end

    it 'calls notify_va_not_configured when no agent mapping exists (DM scope so notification is enqueued)' do
      workspace_resource = double('WorkspaceResource', configs: { 'virtual_agent' => true })
      allow(ServiceBot::Slack::WorkspaceResource).to receive(:new).and_return(workspace_resource)
      allow(AiAgentChannelMapping).to receive(:active_agent_channel_instance_mapping_from_cache)
        .with(@account.id, 'SLACK', 'ABCD1234')
        .and_return(nil)

      Sidekiq::Testing.fake! do
        Sidekiq::Worker.clear_all
        @agent.make_current
        IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input(source: 'DM')).call
        expect(Sidekiq::Queues.jobs_by_worker['ServiceBot::Message::NotificationsWorker'].size).to eq(1)
      end
    end

    it 'does not merge Freddy INTENT_PREFERENCES into channel_context when agent studio is enabled' do
      @agent.make_current
      ctx = IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input(source: 'DM')).send(:channel_context)
      expect(ctx).not_to have_key(:intent_preferences)
    end
  end

  context 'skip_advice? group thread gate (Slack no-mentions multiturn)' do
    # Gate drops thread replies only when multiturn, VA summarize, and Agent Studio are all off.
    # If any one is enabled, processing continues (subject to mention checks).

    it 'skips advice when multiturn, summarize, and agent studio are all off on a thread reply in group scope' do
      @agent.make_current
      allow(Account.current).to receive_messages(
        multiturn_support_in_slack_channel?: false,
        va_summarize_enabled?: false,
        chat_ai_agent_studio_enabled?: false
      )
      expect_any_instance_of(IntegrationServices::Services::Freddy::Advice).not_to receive(:call)

      IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input(source: 'PUBLIC', markdown_text: 'VPN Issues')).call
    end

    it 'does not skip the gate when only agent studio is enabled (multiturn off) on a thread reply in group scope' do
      @agent.make_current
      allow(Account.current).to receive_messages(
        multiturn_support_in_slack_channel?: false,
        va_summarize_enabled?: false,
        chat_ai_agent_studio_enabled?: true
      )
      allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?).and_return(true)
      handler = IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input(source: 'PUBLIC', markdown_text: 'VPN Issues'))
      allow(handler).to receive(:chat_ai_agent_deployed_in_account_level?).and_return(true)
      expect(handler.send(:skip_advice?)).to be false
    end
  end

  it 'selects workspaces integration for virtual_agent_enabled?' do
    @agent.make_current
    workspace_resource = double(Integrations::IntegratedResource,
                                remote_integratable_id: 'ABCD1234',
                                config_data: {
                                  workspace_name: 'TestWorkspace',
                                  channel_id: 12345,
                                  notifications: {
                                    ticket_status_change: true,
                                    ticket_reply: true,
                                    sr_approval: true,
                                    change_approval: true
                                  },
                                  virtual_agent: true
                                }
    )
    allow(ServiceBot::Slack::WorkspaceResource).to receive(:new).with(workspace_id: 'ABCD1234').and_return(workspace_resource)
    allow(workspace_resource).to receive(:configs).and_return(workspace_resource.config_data.with_indifferent_access)
    expect_any_instance_of(IntegrationServices::Services::Freddy::Advice).to receive(:call).exactly(1).times
    IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input).call
  end

  context 'when multi modal support is enabled' do
    it 'adds query_text_with_attachments and attachments in the payload' do
      @agent.make_current
      allow(Account.current).to receive(:mee_multi_modal_support?).and_return(true)
      message_received = IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived.new(input(markdown_text: 'VPN Issues <FC_BOT:USERVICEBOT> '))
      payload = message_received.send(:payload)
      expect(payload[:query_text_with_attachments]).to eq('VPN Issues')
      expect(payload[:attachments]).to eq([{ 'file_name' => 'sample.txt', 'file_size' => 0, 'id' => '123', 'url' => 'https://freshchannel-testing.s3.amazonaws.com' }])
    end
  end

  describe 'INTENT_PREFERENCES' do
    it 'has solution_articles_enabled and service_items_enabled as true' do
      expect(described_class::INTENT_PREFERENCES).to eq({
        solution_articles_enabled: true,
        service_items_enabled: true
      })
    end
  end

  describe '#initialize' do
    it 'sets workspace_id from client channel_unique_id' do
      @agent.make_current
      message_received = described_class.new(input)
      expect(message_received.instance_variable_get(:@workspace_id)).to eq('ABCD1234')
    end
  end

  describe '#va_intent_preferences new flags' do
    before do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
    end

    context 'agent_handover_flow_enabled' do
      it 'is true when mee_agent_live_handover is enabled' do
        allow_any_instance_of(Account).to receive(:mee_agent_live_handover?).and_return(true)
        payload = described_class.new(input).send(:payload)
        expect(payload[:intent_preferences][:agent_handover_flow_enabled]).to be true
      end

      it 'is false when mee_agent_live_handover is disabled' do
        allow_any_instance_of(Account).to receive(:mee_agent_live_handover?).and_return(false)
        payload = described_class.new(input).send(:payload)
        expect(payload[:intent_preferences][:agent_handover_flow_enabled]).to be false
      end
    end

    context 'common_search_threshold_enabled' do
      it 'is true when mee_va_common_search_threshold is enabled' do
        allow_any_instance_of(Account).to receive(:mee_va_common_search_threshold?).and_return(true)
        payload = described_class.new(input).send(:payload)
        expect(payload[:intent_preferences][:common_search_threshold_enabled]).to be true
      end

      it 'is false when mee_va_common_search_threshold is disabled' do
        allow_any_instance_of(Account).to receive(:mee_va_common_search_threshold?).and_return(false)
        payload = described_class.new(input).send(:payload)
        expect(payload[:intent_preferences][:common_search_threshold_enabled]).to be false
      end
    end

    context 'channel_form_filling_disabled' do
      it 'is true when mee_channel_form_filling_disabled is enabled' do
        allow_any_instance_of(Account).to receive(:mee_channel_form_filling_disabled?).and_return(true)
        payload = described_class.new(input).send(:payload)
        expect(payload[:intent_preferences][:channel_form_filling_disabled]).to be true
      end

      it 'is false when mee_channel_form_filling_disabled is not enabled' do
        allow_any_instance_of(Account).to receive(:mee_channel_form_filling_disabled?).and_return(false)
        payload = described_class.new(input).send(:payload)
        expect(payload[:intent_preferences][:channel_form_filling_disabled]).to be false
      end
    end
  end

  describe '#ext_conversation_id' do
    it 'returns ext_conversation_id from params' do
      @agent.make_current
      message_received = described_class.new(input(source: 'PUBLIC'))
      expect(message_received.send(:ext_conversation_id)).to eq('C04G9NQ5NSJ')
    end
  end

  describe '#channel_context workspace and group identifiers' do
    before do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:multiturn_support_in_slack_channel?).and_return(true)
    end

    it 'includes group_parent_id from params' do
      custom_input = input(source: 'PUBLIC', markdown_text: 'test')
      custom_input[:params][:group_parent_id] = 'parent_123'
      message_received = described_class.new(custom_input)
      context = message_received.send(:group_channel_context)
      expect(context[:group_parent_id]).to eq('parent_123')
    end

    it 'includes group_whitelist_state from params' do
      custom_input = input(source: 'PUBLIC', markdown_text: 'test')
      custom_input[:params][:group_whitelist_state] = 'whitelisted'
      message_received = described_class.new(custom_input)
      context = message_received.send(:group_channel_context)
      expect(context[:group_whitelist_state]).to eq('whitelisted')
    end

    it 'includes ext_channel_id from ext_conversation_id' do
      message_received = described_class.new(input(source: 'PUBLIC', markdown_text: 'test'))
      context = message_received.send(:group_channel_context)
      expect(context[:ext_channel_id]).to eq('C04G9NQ5NSJ')
    end

    it 'falls back channel_thread_id to channel_message_id when channel_thread_id is absent' do
      custom_input = input(source: 'PUBLIC', markdown_text: 'test')
      custom_input[:params].delete('channel_thread_id')
      message_received = described_class.new(custom_input)
      context = message_received.send(:group_channel_context)
      expect(context[:channel_thread_id]).to eq(custom_input[:params]['channel_message_id'])
    end

    it 'includes realm_workspace_id from client channel_unique_id' do
      message_received = described_class.new(input(source: 'PUBLIC', markdown_text: 'test'))
      context = message_received.send(:channel_context)
      expect(context[:realm_workspace_id]).to eq('ABCD1234')
    end

    it 'converts group_id to string' do
      message_received = described_class.new(input(source: 'PUBLIC', markdown_text: 'test'))
      context = message_received.send(:channel_context)
      expect(context[:group_id]).to be_a(String)
    end
  end

  describe '#user_email' do
    it 'returns profile_unique_id from first app_user' do
      @agent.make_current
      message_received = described_class.new(input)
      expect(message_received.send(:user_email)).to eq('sravan.kumar@freshworks.com')
    end
  end

  describe '#scope' do
    it 'returns DM when source is DM' do
      @agent.make_current
      message_received = described_class.new(input(source: 'DM'))
      expect(message_received.send(:scope)).to eq('DM')
    end

    it 'returns GROUP when source is not DM' do
      @agent.make_current
      message_received = described_class.new(input(source: 'PUBLIC'))
      expect(message_received.send(:scope)).to eq('GROUP')
    end
  end

  describe '#channel_context ext_conversation_id integration' do
    it 'includes external_group_id from ext_conversation_id in channel context' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      message_received = described_class.new(input)
      payload = message_received.send(:payload)
      expect(payload[:channel_context][:external_group_id]).to eq('C04G9NQ5NSJ')
    end
  end
end

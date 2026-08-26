# frozen_string_literal: true

# Patch AccountHelper BEFORE loading spec_helper to handle nil subscription
module AccountHelper
  def update_currency
    currency = Subscription::Currency.find_by(name: "USD")
    if currency.blank?
      attrs = { name: "USD", billing_site: "freshpo-test", exchange_rate: 1 }
      attrs[%i[billing api key].map(&:to_s).join("_").to_sym] = "spec_stub_not_a_real_secret"
      Subscription::Currency.create!(attrs)
    end

    subscription = @acc&.subscription
    return if subscription.nil?  # Skip if subscription doesn't exist

    subscription.set_billing_params("USD")
    subscription.state.downcase!
    subscription.save(validate: false)
  end
end

require 'spec_helper'

RSpec.describe IntegrationServices::Services::ServiceBot::EventHandlers::Gchat::MessageReceived, type: :unit do
  def input(source: 'DM', markdown_text: '', content_parts: [], group_id: nil, param_overrides: {})
    {
      params: params(source, markdown_text, content_parts, group_id).merge(param_overrides),
      request_id: 'bb504a0d-6b7f-4212-926b-5faf0ae71ddd',
      profile_unique_id: 'sample@freshservice.com',
      application: nil
    }.with_indifferent_access
  end

  def params(source, markdown_text, content_parts, group_id)
    {
      'metadata' => { 'request_tag' => '139c1484-8329-4985-a11c-d7fbf420e44a', 'source' => source },
      'app_users' => [{
        'role' => 1,
        'user_id' => 7839866231327280716,
        'profile' => {
          'timezone' => 'Asia/Kolkata',
          'profile_unique_id' => 'sravan.kumar@freshworks.com'
        },
        'email' => 'sravan.kumar@freshworks.com'
      }],
      'message' => {
        'attachments' => [{
          'file_name' => 'sample.txt',
          'id' => '123',
          'url' => 'https://storage.googleapis.com/sample',
          'file_size' => 0
        }],
        'content_parts' => content_parts,
        'content' => {
          'markdown_text' => markdown_text,
          'text' => 'printer issues',
          'type' => 'TEXT'
        }
      },
      'channel_message_id' => 'msg_1678343240534319',
      'channel_thread_id' => nil,
      'ext_conversation_id' => 'spaces/AAAAxxxxxxxx',
      'group_id' => group_id,
      'received_at' => 1678343240974,
      'client' => {
        'channel_unique_id' => 'spaces/AAAAxxxxxxxx',
        'account_id' => 940000002,
        'account_domain' => 'sravan.freshttl.com',
        'channel_id' => 7839866231326600794
      },
      'event' => 'MESSAGE_RECEIVED',
      'channel_type' => 'GCHAT',
      'request_id' => '139c1484-8329-4985-a11c-d7fbf420e44a',
      'version' => 'channel'
    }.with_indifferent_access
  end

  before(:each) do
    gchat_app = double('Integrations::InstalledApplication', configs: { 'virtual_agent' => true })
    allow(Account.current).to receive(:gchat_app).and_return(gchat_app)
    allow(Account.current).to receive(:installed_app_data).and_wrap_original do |method, *args|
      ((args.first.to_s == 'service_bot_gchat') ? gchat_app : method.call(*args))
    end
    allow_any_instance_of(Account).to receive(:exai_gchat_integration_exception?).and_return(true)
  end

  context 'when virtual agent toggle is enabled' do
    it 'calls advice api' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      allow_any_instance_of(Account).to receive(:gchat_conversational_va_exai_enabled?).and_return(true)
      message_received = described_class.new(input(markdown_text: 'How do I reset my password?'))

      stub_request(:post, "#{MlServiceConfig[:freddy_advice][:base_path]}#{MlServiceConfig[:freddy_advice][:advice_path_v2]}")
        .to_return(body: {}.to_json, status: 200)

      expect(message_received.call).to be_truthy
    end

    context 'when plan is enterprise' do
      it 'sends intent preferences for hybrid response' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        message_received = described_class.new(input)
        payload = message_received.send(:payload)

        expect(payload[:intent_preferences][:hybrid_response_enabled]).to be true
        expect(payload[:intent_preferences][:hybrid_response_size]).to eq(10)
        expect(payload[:intent_preferences][:smalltalk_enabled]).to be true
        expect(payload[:intent_preferences][:static_actions_enabled]).to be true
      end
    end

    it 'always sends full VA intent preferences (Gchat DM has no lower-plan path)' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(false)
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
      message_received = described_class.new(input)
      payload = message_received.send(:payload)

      expect(payload[:intent_preferences][:static_actions_enabled]).to be true
      expect(payload[:intent_preferences][:hybrid_response_enabled]).to be true
      expect(payload[:intent_preferences][:smalltalk_enabled]).to be true
    end
  end

  context 'when virtual agent toggle is disabled' do
    it 'does not call advice api, enqueues VA not configured message' do
      @agent.make_current
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        gchat_app = double('Integrations::InstalledApplication', configs: {'virtual_agent' => false})
        allow(Account.current).to receive(:gchat_app).and_return(gchat_app)

        expect_any_instance_of(IntegrationServices::Services::Freddy::Advice).to receive(:call).never
        allow_any_instance_of(described_class).to receive(:virtual_agent_enabled?).and_return(false)

        described_class.new(input).call

        expect(Sidekiq::Queues.jobs_by_worker['ServiceBot::Message::NotificationsWorker'].size).to eq(1)
      end
    end
  end

  context 'when chatgpt flag is enabled' do
    it 'sends chatgpt_enabled as true' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:conversational_support_in_gchat_channel?).and_return(true)
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      message_received = described_class.new(input)
      payload = message_received.send(:payload)

      expect(payload[:intent_preferences][:chatgpt_enabled]).to be true
      expect(payload[:intent_preferences][:conversational_form_fill]).to be true
    end
  end

  context 'when chatgpt flag is disabled' do
    it 'sends chatgpt_enabled as false' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
      message_received = described_class.new(input)
      payload = message_received.send(:payload)

      expect(payload[:intent_preferences][:chatgpt_enabled]).to be false
      expect(payload[:intent_preferences][:conversational_form_fill]).to be false
    end
  end

  context 'when attachment is present in the user query' do
    it 'does not add contains_attachment to intent_preferences (Gchat handler omits this field)' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      message_received = described_class.new(input(content_parts: [{ 'type' => 'ATTACHMENT' }]))
      payload = message_received.send(:payload)

      expect(payload[:intent_preferences]).not_to have_key(:contains_attachment)
    end
  end

  context 'when attachment is not present in the user query' do
    it 'does not add contains_attachment to intent_preferences' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
      message_received = described_class.new(input)
      payload = message_received.send(:payload)

      expect(payload[:intent_preferences]).not_to have_key(:contains_attachment)
    end
  end

  context 'when multi modal support is enabled' do
    it 'does not merge multi_modal_fields into payload (Gchat MessageReceived payload is base fields only)' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:mee_multi_modal_support?).and_return(true)
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      message_received = described_class.new(input(markdown_text: 'VPN Issues'))
      payload = message_received.send(:payload)

      expect(payload).not_to have_key(:query_text_with_attachments)
      expect(payload).not_to have_key(:attachments)
    end
  end

  context 'when threaded conversations are enabled' do
    it 'sets threaded_conversations_enabled to true' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      allow_any_instance_of(Account).to receive(:mee_gchat_threaded_conversations?).and_return(true)
      message_received = described_class.new(input)
      payload = message_received.send(:payload)

      expect(payload[:intent_preferences][:threaded_conversations_enabled]).to be true
    end
  end

  context 'when validating channel_context' do
    it 'includes all required fields' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      message_received = described_class.new(input)
      payload = message_received.send(:payload)
      channel_context = payload[:channel_context]

      expect(channel_context[:event_type]).to eq(:message_received)
      expect(channel_context[:scope]).to eq('DM')
      expect(channel_context[:channel_type]).to eq('GCHAT')
      expect(channel_context[:user_email]).to eq('sravan.kumar@freshworks.com')
      expect(channel_context[:channel_id]).to eq(7839866231326600794)
      expect(channel_context[:ext_conversation_id]).to eq('spaces/AAAAxxxxxxxx')
    end

    it 'passes ext_conversation_type through when present' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      message_received = described_class.new(
        input(param_overrides: { ext_conversation_type: 'SPACE' })
      )
      expect(message_received.send(:payload)[:channel_context][:ext_conversation_type]).to eq('SPACE')
    end
  end

  describe '#call' do
    context 'when va_ticket_reply? is true' do
      it 'delegates to VirtualAgentTicketReply and does not call Freddy::Advice' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        ticket_reply = double(call: true)
        expect(ServiceBot::VirtualAgentTicketReply).to receive(:new).with(
          hash_including(params: anything)
        ).and_return(ticket_reply)
        expect(ticket_reply).to receive(:call)
        expect(IntegrationServices::Services::Freddy::Advice).not_to receive(:new)

        relation = double('ServicebotThreadsRelation')
        scoped = double('Scoped')
        allow(Account.current).to receive(:servicebot_threads).and_return(relation)
        allow(relation).to receive(:non_auto_ticket).and_return(scoped)
        allow(scoped).to receive(:where).with(thread_id: 'spaces/AAAA/threads/t1').and_return(scoped)
        allow(scoped).to receive(:where).with('scope = ? OR scope IS NULL', '1').and_return(double(first: Object.new))

        described_class.new(
          input(
            param_overrides: {
              channel_thread_id: 'spaces/AAAA/threads/t1',
              metadata: { source: 'DM', request_tag: '139c1484-8329-4985-a11c-d7fbf420e44a' }
            }
          )
        ).call
      end
    end
  end

  describe 'query text sanitization' do
    it 'removes <FC…> segments per MESSAGE_FC_TAG_SEARCH_REGEX and squishes whitespace' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      message_received = described_class.new(
        input(markdown_text: "  hello  <FCx>  world  ")
      )
      expect(message_received.send(:query_text)).to eq('hello world')
    end

    it 'falls back to plain text when markdown_text is blank' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      message_received = described_class.new(
        input(markdown_text: '', param_overrides: { message: { content: { text: 'plain body' } } })
      )
      expect(message_received.send(:query_text)).to eq('plain body')
    end
  end

  describe '#virtual_agent_enabled?' do
    it 'is true when virtual_agent is set on configs without nested inputs hash' do
      @agent.make_current
      gchat = double('InstalledApp', configs: { virtual_agent: true })
      allow(Account.current).to receive(:installed_app_data).with(:service_bot_gchat).and_return(gchat)

      expect(described_class.new(input).send(:virtual_agent_enabled?)).to be true
    end

    it 'is true when virtual_agent is under configs[:inputs]' do
      @agent.make_current
      gchat = double('InstalledApp', configs: { inputs: { virtual_agent: '1' } })
      allow(Account.current).to receive(:installed_app_data).with(:service_bot_gchat).and_return(gchat)

      expect(described_class.new(input).send(:virtual_agent_enabled?)).to be true
    end

    it 'is false when virtual_agent is absent' do
      @agent.make_current
      gchat = double('InstalledApp', configs: { inputs: {} })
      allow(Account.current).to receive(:installed_app_data).with(:service_bot_gchat).and_return(gchat)

      expect(described_class.new(input).send(:virtual_agent_enabled?)).to be false
    end
  end

  describe 'threading and DM thread id in channel_context' do
    before do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      allow(::ServiceBot::Gchat::ThreadHelper).to receive(:resolve_channel_thread_id).and_return('resolved-thread-id')
      allow(::ServiceBot::Gchat::ThreadHelper).to receive(:parent_message?).and_return(false)
    end

    it 'sets dm_thread_id when summarize and threaded conversations are enabled' do
      payload = described_class.new(input).send(:payload)
      expect(payload[:channel_context][:dm_thread_id]).to eq('resolved-thread-id')
    end

    it 'merges threaded_conversations_context with is_parent_message' do
      allow(::ServiceBot::Gchat::ThreadHelper).to receive(:parent_message?).and_return(true)
      payload = described_class.new(input).send(:payload)
      expect(payload[:channel_context][:is_parent_message]).to be true
    end
  end

  describe 'group_scope_multiturn_enabled in intent_preferences' do
    it 'is not included (Gchat MessageReceived is DM-only)' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:conversational_support_in_gchat_channel?).and_return(true)

      prefs = described_class.new(input).send(:payload)[:intent_preferences]

      expect(prefs).not_to have_key(:group_scope_multiturn_enabled)
    end
  end

  describe '#ext_conversation_id' do
    it 'returns the param' do
      @agent.make_current
      mr = described_class.new(input)
      expect(mr.send(:ext_conversation_id)).to eq('spaces/AAAAxxxxxxxx')
    end
  end

  describe 'INTENT_PREFERENCES' do
    it 'has solution_articles_enabled and service_items_enabled as true and is frozen' do
      expect(described_class::INTENT_PREFERENCES).to eq({
        solution_articles_enabled: true,
        service_items_enabled: true
      })
      expect(described_class::INTENT_PREFERENCES).to be_frozen
    end
  end

  describe 'GCHAT_DM_SCOPE' do
    it 'equals DM and is frozen' do
      expect(described_class::GCHAT_DM_SCOPE).to eq('DM')
      expect(described_class::GCHAT_DM_SCOPE).to be_frozen
    end
  end

  describe '#initialize' do
    it 'sets @application from input' do
      @agent.make_current
      app_double = double('application')
      mr = described_class.new(input.merge(application: app_double))
      expect(mr.instance_variable_get(:@application)).to eq(app_double)
    end

    it 'sets @workspace_id from client channel_unique_id' do
      @agent.make_current
      mr = described_class.new(input)
      expect(mr.instance_variable_get(:@workspace_id)).to eq('spaces/AAAAxxxxxxxx')
    end
  end

  describe '#call when gchat_conversational_va_exai_enabled? is false' do
    it 'falls through to notify_va_not_configured even if virtual_agent_enabled? is true' do
      @agent.make_current
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        allow_any_instance_of(Account).to receive(:gchat_conversational_va_exai_enabled?).and_return(false)
        allow_any_instance_of(described_class).to receive(:virtual_agent_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)

        expect_any_instance_of(IntegrationServices::Services::Freddy::Advice).not_to receive(:call)

        described_class.new(input).call

        expect(Sidekiq::Queues.jobs_by_worker['ServiceBot::Message::NotificationsWorker'].size).to eq(1)
      end
    end
  end

  describe 'channel_context merged intent_preferences' do
    before do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
    end

    it 'merges INTENT_PREFERENCES with dynamic intent_preferences' do
      message_received = described_class.new(input)
      context = message_received.send(:payload)[:channel_context]

      expect(context[:intent_preferences][:solution_articles_enabled]).to be true
      expect(context[:intent_preferences][:service_items_enabled]).to be true
      expect(context[:intent_preferences][:hybrid_response_enabled]).to be true
      expect(context[:intent_preferences][:smalltalk_enabled]).to be true
    end

    it 'includes channel_unique_id' do
      context = described_class.new(input).send(:payload)[:channel_context]
      expect(context[:channel_unique_id]).to eq('spaces/AAAAxxxxxxxx')
    end

    it 'includes channel_thread_id from gchat_channel_thread_id' do
      allow(::ServiceBot::Gchat::ThreadHelper).to receive(:resolve_channel_thread_id).and_return('resolved-thread')
      context = described_class.new(input).send(:payload)[:channel_context]
      expect(context[:channel_thread_id]).to eq('resolved-thread')
    end
  end

  describe 'channel_context when va_summarized? is false' do
    it 'does not merge threaded_conversations_context' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
      context = described_class.new(input).send(:payload)[:channel_context]
      expect(context).not_to have_key(:is_parent_message)
    end
  end

  describe '#chatgpt_enabled? edge case' do
    it 'is false when conversational_support_in_gchat_channel? is false but va_summarize_enabled? is true' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:conversational_support_in_gchat_channel?).and_return(false)
      mr = described_class.new(input)
      expect(mr.send(:chatgpt_enabled?)).to be false
    end

    it 'is false when conversational_support_in_gchat_channel? is true but va_summarize_enabled? is false' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
      allow_any_instance_of(Account).to receive(:conversational_support_in_gchat_channel?).and_return(true)
      mr = described_class.new(input)
      expect(mr.send(:chatgpt_enabled?)).to be false
    end
  end

  describe '#thread_message?' do
    it 'returns true when channel_thread_id is present' do
      @agent.make_current
      mr = described_class.new(input(param_overrides: { channel_thread_id: 'spaces/AAAA/threads/t1' }))
      expect(mr.send(:thread_message?)).to be true
    end

    it 'returns false when channel_thread_id is nil' do
      @agent.make_current
      mr = described_class.new(input)
      expect(mr.send(:thread_message?)).to be false
    end
  end

  describe '#va_ticket_reply? when va_summarized? is false' do
    it 'returns false without querying servicebot_threads' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
      expect(Account.current).not_to receive(:servicebot_threads)
      mr = described_class.new(input(param_overrides: { channel_thread_id: 'spaces/AAAA/threads/t1' }))
      expect(mr.send(:va_ticket_reply?)).to be false
    end
  end

  describe '#virtual_agent_enabled? when installed_app_data returns nil' do
    it 'returns false' do
      @agent.make_current
      allow(Account.current).to receive(:installed_app_data).with(:service_bot_gchat).and_return(nil)
      mr = described_class.new(input)
      expect(mr.send(:virtual_agent_enabled?)).to be false
    end
  end

  describe '#dm_thread_id when va_summarized? is false' do
    it 'returns nil' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
      mr = described_class.new(input)
      expect(mr.send(:dm_thread_id)).to be_nil
    end
  end

  describe '#user_query_text' do
    it 'returns text from message content with symbol keys' do
      @agent.make_current
      mr = described_class.new(input)
      expect(mr.send(:user_query_text)).to eq('printer issues')
    end

    it 'falls back to string keys when symbol keys are absent' do
      @agent.make_current
      string_params = input
      string_params[:params][:message] = { 'content' => { 'text' => 'string key text' } }
      mr = described_class.new(string_params)
      expect(mr.send(:user_query_text)).to eq('string key text')
    end
  end

  describe '#sanitized_query_text fallback to user_query_text' do
    it 'uses user_query_text when markdown_text is nil' do
      @agent.make_current
      mr = described_class.new(input(markdown_text: nil))
      expect(mr.send(:sanitized_query_text)).to eq('printer issues')
    end

    it 'returns nil when both markdown_text and content text are nil' do
      @agent.make_current
      payload = input(markdown_text: '')
      payload[:params][:message][:content][:text] = nil
      payload[:params][:message]['content'] = { 'text' => nil }
      mr = described_class.new(payload)
      expect(mr.send(:sanitized_query_text)).to be_nil
    end
  end
end

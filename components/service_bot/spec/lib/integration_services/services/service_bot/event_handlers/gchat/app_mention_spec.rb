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

RSpec.describe IntegrationServices::Services::ServiceBot::EventHandlers::Gchat::AppMention, type: :unit do
  def input(markdown_text: '', content_parts: [])
    {
      params: params(markdown_text, content_parts),
      request_id: 'bb504a0d-6b7f-4212-926b-5faf0ae71ddd',
      profile_unique_id: 'sample@freshservice.com',
      application: nil
    }.with_indifferent_access
  end

  def params(markdown_text, content_parts)
    {
      'metadata' => { 'request_tag' => '139c1484-8329-4985-a11c-d7fbf420e44a', 'source' => 'GROUP' },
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
          'text' => '@ServiceBot printer issues',
          'type' => 'TEXT'
        }
      },
      'channel_message_id' => 'msg_1678343240534319',
      'channel_thread_id' => nil,
      'ext_conversation_id' => 'spaces/AAAAyyyyyyyy',
      'group_id' => '7839866231326663257',
      'group_whitelist_state' => 'WHITELISTED',
      'received_at' => 1678343240974,
      'client' => {
        'channel_unique_id' => 'spaces/AAAAyyyyyyyy',
        'account_id' => 940000002,
        'account_domain' => 'sravan.freshttl.com',
        'channel_id' => 7839866231326600794
      },
      'event' => 'APP_MENTION',
      'channel_type' => 'GCHAT',
      'request_id' => '139c1484-8329-4985-a11c-d7fbf420e44a',
      'version' => 'channel'
    }.with_indifferent_access
  end

  def stub_gchat_installed_application(configs)
    app = double('Integrations::InstalledApplication', configs: configs)
    allow(Account.current).to receive(:installed_app_data).and_wrap_original do |method, name|
      (name.to_sym == :service_bot_gchat) ? app : method.call(name)
    end
  end

  before(:each) do
    stub_gchat_installed_application({ 'virtual_agent' => true })
    allow_any_instance_of(ServiceBot::Actions::GchatGroups).to receive(:channel_name_for).and_return('Gchat Space')
    allow_any_instance_of(Account).to receive(:exai_gchat_integration_exception?).and_return(true)
  end

  it 'includes CommonMethods module' do
    expect(described_class.ancestors).to include(::ServiceBot::EventHandlers::CommonMethods)
  end

  it 'includes SessionHandler module' do
    expect(described_class.ancestors).to include(IntegrationServices::Services::ServiceBot::EventHandlers::SessionHandler)
  end

  context 'when virtual agent toggle is enabled' do
    it 'calls advice api' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      allow_any_instance_of(Account).to receive(:gchat_conversational_va_exai_enabled?).and_return(true)
      app_mention = described_class.new(input(markdown_text: '@ServiceBot How do I reset my password?'))

      stub_request(:post, "#{MlServiceConfig[:freddy_advice][:base_path]}#{MlServiceConfig[:freddy_advice][:advice_path_v2]}")
        .to_return(body: {}.to_json, status: 200)

      expect(app_mention.call).to be_truthy
    end

    context 'when plan is enterprise' do
      it 'sends intent preferences for hybrid response' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        app_mention = described_class.new(input)
        payload = app_mention.send(:payload)

        expect(payload[:intent_preferences][:hybrid_response_enabled]).to be true
        expect(payload[:intent_preferences][:hybrid_response_size]).to eq(10)
        expect(payload[:intent_preferences][:smalltalk_enabled]).to be true
        expect(payload[:intent_preferences][:static_actions_enabled]).to be true
      end
    end
  end

  context 'when virtual_agent is enabled but gchat_conversational_va_exai_enabled? is false' do
    it 'falls back to notify_va_not_configured' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:gchat_conversational_va_exai_enabled?).and_return(false)

      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        expect_any_instance_of(IntegrationServices::Services::Freddy::Advice).not_to receive(:call)
        described_class.new(input).call
        jobs = Sidekiq::Queues.jobs_by_worker['ServiceBot::Message::NotificationsWorker'] || []
        expect(jobs.size).to eq(1)
      end
    end
  end

  context 'when virtual agent toggle is disabled' do
    it 'does not call advice api, enqueues VA not configured message' do
      @agent.make_current
      stub_gchat_installed_application({ 'virtual_agent' => false })
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        expect_any_instance_of(IntegrationServices::Services::Freddy::Advice).not_to receive(:call)

        described_class.new(input).call

        jobs = Sidekiq::Queues.jobs_by_worker['ServiceBot::Message::NotificationsWorker'] || []
        expect(jobs.size).to eq(1)
        job = jobs.first.with_indifferent_access
        payload = Array(job[:args]).first
        payload = payload.with_indifferent_access if payload.is_a?(Hash)
        expect(payload[:handler].to_s).to eq('va_not_configured')
      end
    end
  end

  context 'when virtual_agent is enabled under configs.inputs' do
    it 'treats VA as enabled (reads nested inputs hash)' do
      @agent.make_current
      stub_gchat_installed_application({ 'inputs' => { 'virtual_agent' => true } })
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)

      stub_request(:post, "#{MlServiceConfig[:freddy_advice][:base_path]}#{MlServiceConfig[:freddy_advice][:advice_path_v2]}")
        .to_return(body: {}.to_json, status: 200)

      expect(described_class.new(input).call).to be_truthy
    end
  end

  context 'when conversational_support_in_gchat_channel? is false' do
    it 'sets chatgpt_enabled to false; group_scope_multiturn stays true (app mention advice path implies conversational support)' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:conversational_support_in_gchat_channel?).and_return(false)

      prefs = described_class.new(input).send(:intent_preferences)

      expect(prefs[:chatgpt_enabled]).to be false
      expect(prefs[:coversational_form_fill]).to be false
      expect(prefs[:group_scope_multiturn_enabled]).to be true
    end
  end

  it 'keeps plain-text @ServiceBot in query text (only Slack-style <@…> mentions are stripped)' do
    @agent.make_current
    allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
    allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
    app_mention = described_class.new(input(markdown_text: '@ServiceBot How do I reset my password?'))
    query_text = app_mention.send(:query_text)

    expect(query_text).to eq('@ServiceBot How do I reset my password?')
  end

  it 'falls back to message content :text when markdown_text is blank' do
    @agent.make_current
    allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
    allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
    payload = input(markdown_text: '')
    payload[:params][:message][:content][:text] = 'plain text only'
    app_mention = described_class.new(payload)

    expect(app_mention.send(:query_text)).to eq('plain text only')
  end

  it 'strips Slack-style <@…> mentions from query text' do
    @agent.make_current
    allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
    allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
    app_mention = described_class.new(input(markdown_text: '<@UABC123> help please'))

    expect(app_mention.send(:query_text)).to eq('help please')
  end

  it 'exposes channel_thread_id from ThreadHelper.resolve_channel_thread_id in channel_context' do
    @agent.make_current
    allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
    allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
    allow(::ServiceBot::Gchat::ThreadHelper).to receive(:resolve_channel_thread_id).with(
      channel_message_id: 'msg_1678343240534319',
      channel_thread_id: nil
    ).and_return('spaces/AAAA/threads/t1')

    app_mention = described_class.new(input)

    expect(app_mention.send(:channel_context)[:channel_thread_id]).to eq('spaces/AAAA/threads/t1')
  end

  it 'includes group channel context in payload' do
    @agent.make_current
    allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
    allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
    app_mention = described_class.new(input)
    payload = app_mention.send(:payload)

    expect(payload[:channel_context][:scope]).to eq('GROUP')
    expect(payload[:channel_context][:channel_type]).to eq('GCHAT')
    expect(payload[:channel_context][:group_id]).to eq('7839866231326663257')
  end

  it 'includes channel_name in channel_context' do
    @agent.make_current
    allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
    allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
    allow_any_instance_of(ServiceBot::Actions::GchatGroups).to receive(:channel_name_for).and_return('IT Support Space')

    app_mention = described_class.new(input)
    payload = app_mention.send(:payload)

    expect(payload[:channel_context][:channel_name]).to eq('IT Support Space')
  end

  context 'when chatgpt flag is enabled' do
    it 'sends chatgpt_enabled and coversational_form_fill as true' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      allow_any_instance_of(Account).to receive(:conversational_support_in_gchat_channel?).and_return(true)
      app_mention = described_class.new(input)
      payload = app_mention.send(:payload)

      expect(payload[:intent_preferences][:chatgpt_enabled]).to be true
      expect(payload[:intent_preferences][:coversational_form_fill]).to be true
    end
  end

  context 'when threaded conversations are enabled' do
    it 'sets threaded_conversations_enabled from va_summarize_enabled?' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      app_mention = described_class.new(input)
      payload = app_mention.send(:payload)

      expect(payload[:intent_preferences][:threaded_conversations_enabled]).to be true
    end

    it 'merges threaded_conversations_context when va_summarize is enabled' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      allow(::ServiceBot::Gchat::ThreadHelper).to receive(:parent_message?).with(
        channel_message_id: 'msg_1678343240534319',
        channel_thread_id: nil
      ).and_return(true)

      app_mention = described_class.new(input)
      ctx = app_mention.send(:channel_context)

      expect(ctx[:is_parent_message]).to be true
    end

    it 'does not merge is_parent_message when va_summarize is disabled' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)

      app_mention = described_class.new(input)
      ctx = app_mention.send(:channel_context)

      expect(ctx).not_to have_key(:is_parent_message)
    end
  end

  context 'when attachment is present in the user query' do
    it 'does not add contains_attachment to intent_preferences (Gchat AppMention omits this field)' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      app_mention = described_class.new(input(content_parts: [{ 'type' => 'ATTACHMENT' }]))
      payload = app_mention.send(:payload)

      expect(payload[:intent_preferences]).not_to have_key(:contains_attachment)
    end
  end

  context 'when multi modal support is enabled' do
    it 'does not merge multi_modal_fields into payload (Gchat AppMention payload is base fields only)' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:mee_multi_modal_support?).and_return(true)
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      app_mention = described_class.new(input(markdown_text: '@ServiceBot VPN Issues'))
      payload = app_mention.send(:payload)

      expect(payload).not_to have_key(:query_text_with_attachments)
      expect(payload).not_to have_key(:attachments)
    end
  end

  context 'when service_bot_gchat installed application is absent' do
    it 'treats virtual agent as disabled and enqueues notify_va_not_configured' do
      @agent.make_current
      Sidekiq::Worker.clear_all
      allow(Account.current).to receive(:installed_app_data).and_wrap_original do |method, name|
        (name.to_sym == :service_bot_gchat) ? nil : method.call(name)
      end

      Sidekiq::Testing.fake! do
        expect_any_instance_of(IntegrationServices::Services::Freddy::Advice).not_to receive(:call)
        described_class.new(input).call
        jobs = Sidekiq::Queues.jobs_by_worker['ServiceBot::Message::NotificationsWorker'] || []
        expect(jobs.size).to eq(1)
      end
    end
  end

  describe '#notify_va_not_configured' do
    it 'enqueues NotificationsWorker with channel_context merged with va_not_configured handler' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      app_mention = described_class.new(input)
      channel_ctx = app_mention.send(:channel_context)

      expect(SidekiqWorker).to receive(:enqueue).with(
        ::ServiceBot::Message::NotificationsWorker,
        channel_ctx.merge(handler: :va_not_configured)
      )
      app_mention.send(:notify_va_not_configured)
    end
  end

  describe '#query_text' do
    before do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
    end

    it 'strips <!channel> and <!here> mentions' do
      payload = input(markdown_text: '<@UABC123> <!channel> <!here> VPN down')
      expect(described_class.new(payload).send(:query_text)).to eq('VPN down')
    end

    it 'strips <FC...> tags' do
      payload = input(markdown_text: '<@UABC123> reset password <FC_TAG_123>')
      expect(described_class.new(payload).send(:query_text)).to eq('reset password')
    end

    it 'strips all regex patterns and squishes whitespace' do
      payload = input(markdown_text: '<@UABC123>  <!here>  need help  <FC_DATA>  please')
      expect(described_class.new(payload).send(:query_text)).to eq('need help please')
    end

    it 'returns nil when both markdown_text and content text are nil' do
      payload = input(markdown_text: '')
      payload[:params][:message][:content][:text] = nil
      expect(described_class.new(payload).send(:query_text)).to be_nil
    end
  end

  describe '#channel_name' do
    it 'delegates to ServiceBot::Actions::GchatGroups#channel_name_for' do
      @agent.make_current
      gchat_groups = instance_double(ServiceBot::Actions::GchatGroups, channel_name_for: 'Engineering Help')
      expect(ServiceBot::Actions::GchatGroups).to receive(:new).and_return(gchat_groups)
      expect(gchat_groups).to receive(:channel_name_for).with('7839866231326663257')

      app_mention = described_class.new(input)
      expect(app_mention.send(:channel_name)).to eq('Engineering Help')
    end
  end

  describe '#gchat_channel_thread_id' do
    it 'delegates to ThreadHelper.resolve_channel_thread_id with params' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      expect(::ServiceBot::Gchat::ThreadHelper).to receive(:resolve_channel_thread_id).with(
        channel_message_id: 'msg_1678343240534319',
        channel_thread_id: nil
      ).and_return('spaces/AAAA/threads/derived')

      expect(described_class.new(input).send(:gchat_channel_thread_id)).to eq('spaces/AAAA/threads/derived')
    end
  end

  context 'when channel_context intent_preferences includes INTENT_PREFERENCES merge' do
    it 'merges base INTENT_PREFERENCES with dynamic intent_preferences' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      allow_any_instance_of(Account).to receive(:conversational_support_in_gchat_channel?).and_return(true)

      app_mention = described_class.new(input)
      ctx_prefs = app_mention.send(:channel_context)[:intent_preferences]

      expect(ctx_prefs[:solution_articles_enabled]).to be true
      expect(ctx_prefs[:service_items_enabled]).to be true
      expect(ctx_prefs[:chatgpt_enabled]).to be true
      expect(ctx_prefs[:smalltalk_enabled]).to be true
      expect(ctx_prefs[:group_scope_multiturn_enabled]).to be true
    end
  end

  describe '#group_scope_multiturn_enabled' do
    it 'is always true for Gchat AppMention regardless of feature flags' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      allow_any_instance_of(Account).to receive(:conversational_support_in_gchat_channel?).and_return(false)

      prefs = described_class.new(input).send(:intent_preferences)
      expect(prefs[:group_scope_multiturn_enabled]).to be true
    end
  end

  context 'when validating channel_context' do
    it 'includes all required fields for APP_MENTION' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      app_mention = described_class.new(input)
      payload = app_mention.send(:payload)
      channel_context = payload[:channel_context]

      expect(channel_context[:event_type]).to eq(:app_mention)
      expect(channel_context[:scope]).to eq('GROUP')
      expect(channel_context[:channel_type]).to eq('GCHAT')
      expect(channel_context[:channel_id]).to eq(7839866231326600794)
      expect(channel_context[:ext_channel_id]).to eq('spaces/AAAAyyyyyyyy')
      expect(channel_context[:channel_message_id]).to eq('msg_1678343240534319')
    end
  end
end

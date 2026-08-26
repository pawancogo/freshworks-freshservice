# frozen_string_literal: true

require 'rails_helper'
require_relative '../../solution_articles_params_helpers'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::SolutionArticles::PrivateHandler, type: :controller do
  include SolutionArticlesParamsHelpers
  include SolutionsHelper

  before do
    allow(SlackBlockKitBuilder).to receive(:render).and_return({ 'cards' => [] })
  end

  def gchat_article_params(**opts)
    params = article_params(**opts)
    params.merge('channel_context' => params['channel_context'].merge('channel_type' => 'gchat'))
  end

  describe '#call' do
    context 'when scope is DM' do
      it 'skips ask_user_to_check_dm_in_channel and posts only article suggestions to DM' do
        input_articles = create_articles(visibility: :agents, size: 3)
        params = article_params(visibility: :agents, input_articles: input_articles, scope: 'DM')
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).once.and_return(double('PostMessage', call: 'success'))

        described_class.new(articles: input_articles, params: params).call
      end

      it 'posts context switch event to freddy when DM thread support is off' do
        input_articles = create_articles(visibility: :agents, size: 2)
        params = article_params(visibility: :agents, input_articles: input_articles, scope: 'DM')
        expect(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).to receive(:new).with(params: params).and_return(double('FreddyContextSwitchEvent', call: nil))

        allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: 'success'))
        described_class.new(articles: input_articles, params: params).call
      end

      it 'does not enqueue PostAsyncMessageWorker for see results button' do
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        input_articles = create_articles(visibility: :agents, size: 2)
        params = article_params(visibility: :agents, input_articles: input_articles, scope: 'DM')
        allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: 'success'))
        expect(SidekiqWorker).not_to receive(:enqueue).with(ServiceBot::ExperienceHandler::PostAsyncMessageWorker, any_args)

        described_class.new(articles: input_articles, params: params).call
      end
    end

    context 'when scope is GROUP' do
      it 'asks user to check DM in channel and posts article suggestions to DM' do
        input_articles = create_articles(visibility: :agents, size: 3)
        params = article_params(visibility: :agents, input_articles: input_articles, scope: 'GROUP')
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).at_least(:twice).and_return(double('PostMessage', call: 'success'))
        allow(SidekiqWorker).to receive(:enqueue)

        described_class.new(articles: input_articles, params: params).call
      end

      context 'when an in-channel typing-card stream_id is cached' do
        let(:input_articles) { create_articles(visibility: :agents, size: 2) }
        let(:params) { article_params(visibility: :agents, input_articles: input_articles, scope: 'GROUP') }
        let(:update_message_double) { double('UpdateMessage', call: 'updated') }
        let(:post_message_double) { double('PostMessage', call: 'posted') }

        before do
          @key_present = true
          allow(BaseRedis).to receive(:get_key) { @key_present ? 'space-1.msg-1' : nil }
          allow(BaseRedis).to receive(:remove_key) { @key_present = false }
          allow(SidekiqWorker).to receive(:enqueue)
          allow(ServiceBot::Actions::UpdateMessage).to receive(:new).and_return(update_message_double)
          allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(post_message_double)
        end

        it 'updates the channel typing card with the check-DM payload and posts the DM article suggestion fresh' do
          expect(ServiceBot::Actions::UpdateMessage).to receive(:new)
            .with(payload: hash_including(stream_id: 'space-1.msg-1'))
            .once
            .and_return(update_message_double)
          expect(BaseRedis).to receive(:remove_key).at_least(:once) { @key_present = false }
          expect(ServiceBot::Actions::PostMessage).to receive(:new)
            .with(payload: anything)
            .at_least(:once)
            .and_return(post_message_double)

          described_class.new(articles: input_articles, params: params).call
        end
      end

      context 'when conversational_support (va_summarize) is disabled' do
        it 'does not enqueue PostAsyncMessageWorker (see-results flow removed from handler)' do
          allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
          input_articles = create_articles(visibility: :agents, size: 2)
          params = article_params(visibility: :agents, input_articles: input_articles, scope: 'GROUP')
          allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: 'success'))
          expect(SidekiqWorker).not_to receive(:enqueue).with(ServiceBot::ExperienceHandler::PostAsyncMessageWorker, any_args)

          described_class.new(articles: input_articles, params: params).call
        end
      end

      context 'when dm_thread_support (va_summarize) is enabled' do
        it 'sets va scope switch metadata in redis and skips context switch event' do
          allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
          input_articles = create_articles(visibility: :agents, size: 2)
          params = article_params(visibility: :agents, input_articles: input_articles, scope: 'GROUP')
          allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: 'success'))
          allow(SidekiqWorker).to receive(:enqueue)
          expect(ServiceBot::VaContextSwitchDataStore).to receive(:new).with(params: params).and_return(double('VaContextSwitchDataStore', call: nil))
          expect(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).not_to receive(:new)

          described_class.new(articles: input_articles, params: params).call
        end
      end

      context 'when dm_thread_support is disabled' do
        it 'posts context switch event to freddy' do
          allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
          input_articles = create_articles(visibility: :agents, size: 2)
          params = article_params(visibility: :agents, input_articles: input_articles, scope: 'GROUP')
          allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: 'success'))
          allow(SidekiqWorker).to receive(:enqueue)
          expect(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).to receive(:new).with(params: params).and_return(double('FreddyContextSwitchEvent', call: nil))

          described_class.new(articles: input_articles, params: params).call
        end
      end
    end
  end

  describe '#public?' do
    it 'returns false' do
      input_articles = create_articles(visibility: :agents, size: 1)
      handler = described_class.new(articles: input_articles, params: article_params(scope: 'DM'))
      expect(handler.send(:public?)).to be false
    end
  end

  describe '#scope' do
    it 'returns DM (hardcoded for private handler)' do
      input_articles = create_articles(visibility: :agents, size: 1)
      handler = described_class.new(articles: input_articles, params: article_params(scope: 'GROUP'))
      expect(handler.send(:scope)).to eq('DM')
    end
  end

  describe '#ask_user_to_check_dm_payload' do
    it 'builds channel payload with simple_message template and channel_context' do
      input_articles = create_articles(visibility: :agents, size: 1)
      params = gchat_article_params(visibility: :agents, input_articles: input_articles, scope: 'GROUP')
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_call_original

      handler = described_class.new(articles: input_articles, params: params)
      handler.send(:ask_user_to_check_dm_payload)

      expect(ServiceBot::Actions::MessagePayloadFactory).to have_received(:new).with(
        context: hash_including(channel_type: 'gchat'),
        template: :gchat_simple_message,
        template_params: hash_including(:message)
      )
    end

    it 'returns payload with realm GCHAT' do
      input_articles = create_articles(visibility: :agents, size: 1)
      params = gchat_article_params(visibility: :agents, input_articles: input_articles, scope: 'GROUP')
      allow(SlackBlockKitBuilder).to receive(:render).and_return('cards' => [])

      handler = described_class.new(articles: input_articles, params: params)
      payload = handler.send(:ask_user_to_check_dm_payload)

      expect(payload[:realm]).to eq('gchat')
      expect(payload[:body]).to have_key('GCHAT')
    end
  end

  describe '#check_dm_message' do
    it 'returns the gchat article private message copy' do
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      input_articles = create_articles(visibility: :agents, size: 1)
      handler = described_class.new(articles: input_articles, params: gchat_article_params(scope: 'GROUP'))

      expect(handler.send(:check_dm_message)).to eq(I18n.t('integrations.service_bot.gchat.article_private_message'))
    end

    it 'returns the same gchat copy regardless of conversational_support flag' do
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
      input_articles = create_articles(visibility: :agents, size: 1)
      handler = described_class.new(articles: input_articles, params: gchat_article_params(scope: 'GROUP'))

      expect(handler.send(:check_dm_message)).to eq(I18n.t('integrations.service_bot.gchat.article_private_message'))
    end
  end

  describe '#dm_thread_support_enabled?' do
    it 'returns true when scope is GROUP and va_summarize is enabled' do
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      input_articles = create_articles(visibility: :agents, size: 1)
      handler = described_class.new(articles: input_articles, params: gchat_article_params(scope: 'GROUP'))

      expect(handler.send(:dm_thread_support_enabled?)).to be true
    end

    it 'returns false when scope is DM' do
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      input_articles = create_articles(visibility: :agents, size: 1)
      handler = described_class.new(articles: input_articles, params: gchat_article_params(scope: 'DM'))

      expect(handler.send(:dm_thread_support_enabled?)).to be false
    end

    it 'returns false when va_summarize is disabled' do
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
      input_articles = create_articles(visibility: :agents, size: 1)
      handler = described_class.new(articles: input_articles, params: gchat_article_params(scope: 'GROUP'))

      expect(handler.send(:dm_thread_support_enabled?)).to be false
    end
  end

  describe 'SolutionArticles::Payload module methods' do
    describe '#context_switch_message (private)' do
      it 'returns nil when context_switch? is false (DM scope)' do
        input_articles = create_articles(visibility: :agents, size: 1)
        handler = described_class.new(articles: input_articles, params: gchat_article_params(scope: 'DM'))
        expect(handler.send(:context_switch_message)).to be_nil
      end

      it 'delegates to ContextSwitchMessageBuilder when context_switch? is true (GROUP scope, private)' do
        input_articles = create_articles(visibility: :agents, size: 1)
        handler = described_class.new(articles: input_articles, params: gchat_article_params(scope: 'GROUP'))
        allow(handler).to receive(:public?).and_return(false)
        allow(ServiceBot::FreddyCallbackHandlers::Gchat::ContextSwitchMessageBuilder).to receive(:new).and_return(
          double('Builder', call: 'Continue in DM')
        )
        expect(handler.send(:context_switch_message)).to eq('Continue in DM')
      end
    end

    describe '#article_citation_links (private)' do
      it 'appends trace_id and conversation_id to internal article URL' do
        input_articles = create_articles(visibility: :anyone, size: 1)
        params = gchat_article_params(scope: 'DM').merge(
          'message_id' => 'trace-abc',
          'conversation_id' => 'conv-xyz'
        )
        params['responses'] = [params['responses'][0].merge(
          'intent_meta' => params.dig('responses', 0, 'intent_meta', 'articles') ? params['responses'][0]['intent_meta'] : {
            'articles' => [{ 'id_at_source' => 1 }],
            'summarized_content' => nil,
            'status' => nil
          }
        )]
        handler = described_class.new(articles: input_articles, params: params)
        allow_any_instance_of(Solution::Article).to receive(:external?).and_return(false)
        allow_any_instance_of(Solution::Article).to receive(:direct_url).and_return('https://example.com/article/1')
        allow_any_instance_of(Solution::Article).to receive(:title).and_return('Test Article')

        links = handler.send(:article_citation_links)
        internal_link = links.find { |l| l[:url].to_s.include?('trace_id=') }
        expect(internal_link).not_to be_nil
        expect(internal_link[:url]).to include('trace_id=')
        expect(internal_link[:url]).to include('conversation_id=')
      end

      it 'includes external article URL from document_uri' do
        input_articles = create_articles(visibility: :anyone, size: 1)
        params_with_external = gchat_article_params(scope: 'DM').deep_dup
        params_with_external['responses'][0]['intent_meta']['articles'] = [
          { 'id_at_source' => 1, 'source_type' => 'external', 'title_text' => 'External <Doc>', 'document_uri' => 'https://external.example.com/doc' }
        ]
        handler = described_class.new(articles: input_articles, params: params_with_external)
        allow(handler).to receive(:external_articles).and_return(
          [{ title_text: 'External <Doc>', document_uri: 'https://external.example.com/doc', source_type: 'external' }.with_indifferent_access]
        )

        links = handler.send(:article_citation_links)
        external_link = links.find { |l| l[:url].to_s.include?('external.example.com') }
        expect(external_link).not_to be_nil
        expect(external_link[:url]).to eq('https://external.example.com/doc')
        expect(external_link[:text]).to include('&lt;Doc&gt;')
      end
    end

    describe '#user_handle (private)' do
      it 'returns @-prefixed username from current user email' do
        input_articles = create_articles(visibility: :agents, size: 1)
        handler = described_class.new(articles: input_articles, params: gchat_article_params(scope: 'DM'))
        user = instance_double(User, email: 'john.doe@example.com')
        allow(User).to receive(:current).and_return(user)
        expect(handler.send(:user_handle)).to eq('@john.doe')
      end
    end

    describe '#summarized_content (private)' do
      it 'returns summarized_content from first response intent_meta' do
        input_articles = create_articles(visibility: :agents, size: 1)
        params = gchat_article_params(scope: 'DM')
        params['responses'][0]['intent_meta']['summarized_content'] = 'This is a summary'
        handler = described_class.new(articles: input_articles, params: params)
        expect(handler.send(:summarized_content)).to eq('This is a summary')
      end

      it 'returns nil when summarized_content is absent' do
        input_articles = create_articles(visibility: :agents, size: 1)
        params = gchat_article_params(scope: 'DM')
        params['responses'][0]['intent_meta'].delete('summarized_content')
        handler = described_class.new(articles: input_articles, params: params)
        expect(handler.send(:summarized_content)).to be_nil
      end
    end

    describe '#suggested_articles (private)' do
      it 'returns up to SUGGESTION_COUNT (3) articles' do
        input_articles = create_articles(visibility: :agents, size: 5)
        handler = described_class.new(articles: input_articles, params: gchat_article_params(scope: 'DM'))
        expect(handler.send(:suggested_articles).size).to eq(3)
      end

      it 'returns all articles when count is less than SUGGESTION_COUNT' do
        input_articles = create_articles(visibility: :agents, size: 2)
        handler = described_class.new(articles: input_articles, params: gchat_article_params(scope: 'DM'))
        expect(handler.send(:suggested_articles).size).to eq(2)
      end
    end

    describe '#external_articles (private)' do
      it 'returns only articles with source_type == external' do
        input_articles = create_articles(visibility: :agents, size: 1)
        params = gchat_article_params(scope: 'DM')
        params['responses'][0]['intent_meta']['articles'] = [
          { 'id_at_source' => 1, 'source_type' => 'internal' },
          { 'id_at_source' => 2, 'source_type' => 'external' }
        ]
        handler = described_class.new(articles: input_articles, params: params)
        result = handler.send(:external_articles)
        expect(result.size).to eq(1)
        expect(result.first['source_type']).to eq('external')
      end

      it 'returns empty array when no external articles' do
        input_articles = create_articles(visibility: :agents, size: 1)
        params = gchat_article_params(scope: 'DM')
        params['responses'][0]['intent_meta']['articles'] = [
          { 'id_at_source' => 1, 'source_type' => 'internal' }
        ]
        handler = described_class.new(articles: input_articles, params: params)
        expect(handler.send(:external_articles)).to be_empty
      end
    end

    describe '#list_feedback_controls (private)' do
      it 'returns feedback_controls hash with show_thumbs_up and show_thumbs_down set to true' do
        input_articles = create_articles(visibility: :agents, size: 1)
        handler = described_class.new(articles: input_articles, params: gchat_article_params(scope: 'DM'))
        allow(handler).to receive(:template_values).and_return({ feedback_controls: { some_key: true } })
        result = handler.send(:list_feedback_controls)
        expect(result[:feedback_controls][:show_thumbs_up]).to be true
        expect(result[:feedback_controls][:show_thumbs_down]).to be true
      end

      it 'merges with empty hash when template_values has no feedback_controls' do
        input_articles = create_articles(visibility: :agents, size: 1)
        handler = described_class.new(articles: input_articles, params: gchat_article_params(scope: 'DM'))
        allow(handler).to receive(:template_values).and_return({})
        result = handler.send(:list_feedback_controls)
        expect(result[:feedback_controls][:show_thumbs_up]).to be true
        expect(result[:feedback_controls][:show_thumbs_down]).to be true
      end
    end

    describe '#article_suggestions (private)' do
      it 'returns article_suggestions_summarized when summarized_content is present' do
        input_articles = create_articles(visibility: :agents, size: 1)
        params = gchat_article_params(scope: 'DM')
        params['responses'][0]['intent_meta']['summarized_content'] = 'Some summary'
        handler = described_class.new(articles: input_articles, params: params)
        summarized_double = double('summarized')
        allow(handler).to receive(:article_suggestions_summarized).and_return(summarized_double)
        expect(handler.send(:article_suggestions)).to eq(summarized_double)
      end

      it 'returns article_suggestions_list when summarized_content is absent' do
        input_articles = create_articles(visibility: :agents, size: 1)
        params = gchat_article_params(scope: 'DM')
        params['responses'][0]['intent_meta'].delete('summarized_content')
        handler = described_class.new(articles: input_articles, params: params)
        list_double = double('list')
        allow(handler).to receive(:article_suggestions_list).and_return(list_double)
        expect(handler.send(:article_suggestions)).to eq(list_double)
      end
    end

    describe '#article_suggestions_summarized (private)' do
      it 'builds MessagePayloadFactory with gchat_kbase_articles_summary template' do
        @agent.make_current
        input_articles = create_articles(visibility: :agents, size: 1)
        params = gchat_article_params(scope: 'DM')
        params['responses'][0]['intent_meta']['summarized_content'] = 'Summary text'
        handler = described_class.new(articles: input_articles, params: params)
        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_call_original
        allow(ServiceBot::Gchat::SummarizedContentFormatter).to receive(:call).and_return('Formatted')
        handler.send(:article_suggestions_summarized)
        expect(ServiceBot::Actions::MessagePayloadFactory).to have_received(:new).with(
          hash_including(template: :gchat_kbase_articles_summary)
        )
      end
    end

    describe '#article_suggestions_list (private)' do
      it 'builds MessagePayloadFactory with gchat_kbase_articles_list template' do
        input_articles = create_articles(visibility: :agents, size: 1)
        params = gchat_article_params(scope: 'DM')
        handler = described_class.new(articles: input_articles, params: params)
        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_call_original
        allow(handler).to receive(:template_values).and_return({ feedback_controls: {} })
        handler.send(:article_suggestions_list)
        expect(ServiceBot::Actions::MessagePayloadFactory).to have_received(:new).with(
          hash_including(template: :gchat_kbase_articles_list)
        )
      end
    end
  end
end

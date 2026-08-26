# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::SolutionArticles::Payload, type: :unit do
  let(:dummy_class) do
    Class.new do
      include ServiceBot::FreddyCallbackHandlers::Gchat::SolutionArticles::Payload

      attr_accessor :articles

      def initialize(params:, articles:)
        @params = params
        @articles = articles
      end

      def public?
        false
      end

      def scope
        @params[:channel_context][:scope]
      end

      def trace_id
        'trace-xyz-456'
      end

      # +channel_context+ is supplied by +StreamingMessageHandler+ on the real
      # host classes (PrivateHandler/PublicHandler). The dummy class doesn't
      # include that mixin, so re-expose the same shape from +@params+.
      def channel_context
        @params[:channel_context]
      end
    end
  end

  let(:channel_context) { { scope: 'DM', channel_type: 'GCHAT' } }
  let(:article) do
    double('Article',
      id: 1,
      title: 'Reset Password Guide',
      direct_url: 'https://example.com/articles/1',
      external?: false)
  end

  let(:params) do
    {
      channel_context: channel_context,
      conversation_id: 'conv-456',
      query_text: 'how to reset password',
      responses: [{
        intent_meta: {
          summarized_content: nil,
          articles: []
        }
      }]
    }.with_indifferent_access
  end

  let(:instance) { dummy_class.new(params: params, articles: [article, article, article, article]) }

  before do
    user = double('User', email: 'test@freshservice.com')
    allow(User).to receive(:current).and_return(user)
    allow(instance).to receive(:template_common_values).and_return({ trace_id: 'trace-xyz-456' })
    allow(ServiceBot::TemplateValues::SolutionArticles).to receive(:new).and_return(
      double(call: { feedback_controls: {} })
    )
  end

  describe 'SUGGESTION_COUNT' do
    it 'equals 3' do
      expect(described_class::SUGGESTION_COUNT).to eq(3)
    end
  end

  describe '#suggested_articles' do
    it 'returns at most SUGGESTION_COUNT articles' do
      result = instance.send(:suggested_articles)
      expect(result.size).to eq(3)
    end
  end

  describe '#summarized_content' do
    context 'when summarized_content is present' do
      let(:params) do
        {
          channel_context: channel_context,
          conversation_id: 'conv-456',
          query_text: 'test',
          responses: [{ intent_meta: { summarized_content: 'Summary here', articles: [] } }]
        }.with_indifferent_access
      end

      it 'returns the summarized_content from response' do
        expect(instance.send(:summarized_content)).to eq('Summary here')
      end
    end

    context 'when summarized_content is nil' do
      it 'returns nil' do
        expect(instance.send(:summarized_content)).to be_nil
      end
    end
  end

  describe '#article_suggestions' do
    it 'returns list suggestions when no summarized content' do
      payload = instance_double(ServiceBot::Actions::MessagePayloadFactory)
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(payload)
      expect(instance.send(:article_suggestions)).to eq(payload)
    end

    context 'when summarized_content is present' do
      let(:params) do
        {
          channel_context: channel_context,
          conversation_id: 'conv-456',
          query_text: 'how to reset password',
          responses: [{ intent_meta: { summarized_content: 'Here is the summary', articles: [] } }]
        }.with_indifferent_access
      end

      it 'returns summarized suggestions via article_suggestions_summarized' do
        allow(ServiceBot::Gchat::SummarizedContentFormatter).to receive(:call).and_return('Formatted summary')
        payload = instance_double(ServiceBot::Actions::MessagePayloadFactory)
        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(payload)
        expect(instance.send(:article_suggestions)).to eq(payload)
        expect(ServiceBot::Actions::MessagePayloadFactory).to have_received(:new).with(
          context: anything,
          template: :gchat_kbase_articles_summary,
          template_params: hash_including(:summarized_content, :articles, :external_articles, :article_citation_links)
        )
      end
    end
  end

  describe '#summarized_template_params' do
    it 'merges template_values with list_feedback_controls' do
      result = instance.send(:summarized_template_params)
      expect(result).to have_key(:feedback_controls)
      expect(result[:feedback_controls]).to include(show_thumbs_up: true, show_thumbs_down: true)
    end
  end

  describe '#user_handle' do
    it 'returns @username from email' do
      expect(instance.send(:user_handle)).to eq('@test')
    end
  end

  describe '#external_articles' do
    context 'when intent_meta has external articles' do
      let(:params) do
        {
          channel_context: channel_context,
          conversation_id: 'conv-456',
          query_text: 'test',
          responses: [{ intent_meta: {
            summarized_content: nil,
            articles: [
              { source_type: 'external', title_text: 'External Doc', document_uri: 'https://ext.com/doc' },
              { source_type: 'internal', title_text: 'Internal Doc' }
            ]
          } }]
        }.with_indifferent_access
      end

      it 'returns only articles with source_type external' do
        result = instance.send(:external_articles)
        expect(result.size).to eq(1)
        expect(result.first[:source_type]).to eq('external')
      end
    end
  end

  describe '#article_citation_links' do
    it 'returns an array of citation link hashes for internal and external articles' do
      allow(instance).to receive(:external_articles).and_return([
        { title_text: 'Ext Article', document_uri: 'https://ext.com/1' }
      ])
      result = instance.send(:article_citation_links)
      expect(result).to be_an(Array)
      expect(result.size).to eq(4) # 3 suggested + 1 external
    end

    it 'appends tracking params to internal article URLs' do
      allow(instance).to receive(:external_articles).and_return([])
      result = instance.send(:article_citation_links)
      result.each do |link|
        expect(link[:url]).to include('trace_id=trace-xyz-456')
        expect(link[:url]).to include('conversation_id=conv-456')
      end
    end

    it 'omits tracking params for external articles' do
      ext_article = double('ExtArticle', id: 2, title: 'External Guide', direct_url: 'https://ext.com/2', external?: true)
      inst = dummy_class.new(params: params, articles: [ext_article])
      allow(inst).to receive(:template_common_values).and_return({ trace_id: 'trace-xyz-456' })
      allow(inst).to receive(:external_articles).and_return([])
      result = inst.send(:article_citation_links)
      expect(result.first[:url]).to eq('https://ext.com/2')
      expect(result.first[:url]).not_to include('trace_id')
    end
  end

  describe '#context_switch?' do
    context 'when scope is GROUP and not public' do
      let(:channel_context) { { scope: 'GROUP', channel_type: 'GCHAT' } }

      it 'returns true' do
        expect(instance.send(:context_switch?)).to be true
      end
    end

    context 'when scope is DM' do
      it 'returns false' do
        expect(instance.send(:context_switch?)).to be false
      end
    end
  end

  describe '#context_switch_message' do
    context 'when context_switch? is true' do
      let(:channel_context) { { scope: 'GROUP', channel_type: 'GCHAT' } }

      it 'delegates to ContextSwitchMessageBuilder' do
        builder = instance_double(ServiceBot::FreddyCallbackHandlers::Gchat::ContextSwitchMessageBuilder, call: 'msg')
        allow(ServiceBot::FreddyCallbackHandlers::Gchat::ContextSwitchMessageBuilder).to receive(:new).and_return(builder)
        expect(instance.send(:context_switch_message)).to eq('msg')
      end
    end

    context 'when context_switch? is false' do
      it 'returns nil' do
        expect(instance.send(:context_switch_message)).to be_nil
      end
    end
  end

  describe '#list_feedback_controls' do
    it 'merges show_thumbs_up and show_thumbs_down into feedback_controls' do
      result = instance.send(:list_feedback_controls)
      expect(result[:feedback_controls][:show_thumbs_up]).to be true
      expect(result[:feedback_controls][:show_thumbs_down]).to be true
    end
  end

  describe '#params (private)' do
    it 'returns hash with params and result_articles' do
      result = instance.send(:params)
      expect(result[:result_articles]).to eq(instance.articles)
    end
  end
end

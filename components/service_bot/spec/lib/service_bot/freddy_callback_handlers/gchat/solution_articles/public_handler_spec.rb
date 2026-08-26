# frozen_string_literal: true

require 'rails_helper'
require_relative '../../solution_articles_params_helpers'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::SolutionArticles::PublicHandler, type: :controller do
  include SolutionArticlesParamsHelpers
  include SolutionsHelper

  describe '#call' do
    it 'posts article suggestions in channel' do
      solution_articles = create_articles(visibility: :anyone, size: 3)
      params = article_params(input_articles: solution_articles, scope: 'GROUP')
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).once.and_return(double('PostMessage', call: 'success'))
      described_class.new(articles: solution_articles, params: params).call
    end

    it 'uses channel_payload from article_suggestions' do
      solution_articles = create_articles(visibility: :anyone, size: 2)
      params = article_params(input_articles: solution_articles, scope: 'GROUP')
      post_message_double = double('PostMessage', call: 'success')
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(post_message_double)

      handler = described_class.new(articles: solution_articles, params: params)
      payload = handler.send(:article_suggestions_payload)
      expect(payload).to eq(handler.send(:article_suggestions).channel_payload)

      handler.call
    end

    it 'invokes post_article_suggestions_in_channel when called' do
      solution_articles = create_articles(visibility: :anyone, size: 2)
      params = article_params(input_articles: solution_articles, scope: 'GROUP')
      handler = described_class.new(articles: solution_articles, params: params)
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: 'success'))

      expect(handler).to receive(:post_article_suggestions_in_channel).and_call_original
      handler.call
    end

    context 'when summarized content is present' do
      before do
        @agent.make_current
        allow(SlackBlockKitBuilder).to receive(:render).and_return({ 'cards' => [] })
      end

      it 'posts article suggestions once with summarized payload' do
        solution_articles = create_articles(visibility: :anyone, size: 2)
        params = article_params(
          input_articles: solution_articles,
          scope: 'GROUP',
          summarized_content: 'Sample summary'
        )
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).once.and_return(double('PostMessage', call: 'success'))

        described_class.new(articles: solution_articles, params: params).call
      end
    end

    context 'when more than 3 articles are passed' do
      it 'limits suggested_articles to 3 (SUGGESTION_COUNT) and posts once' do
        solution_articles = create_articles(visibility: :anyone, size: 5)
        params = article_params(input_articles: solution_articles, size: 5, scope: 'GROUP')
        handler = described_class.new(articles: solution_articles, params: params)

        expect(handler.send(:suggested_articles).size).to eq(3)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).once.and_return(double('PostMessage', call: 'success'))
        handler.call
      end
    end
  end

  describe '#post_article_suggestions_in_channel' do
    it 'instantiates PostMessage with article_suggestions_payload and calls it' do
      solution_articles = create_articles(visibility: :anyone, size: 2)
      params = article_params(input_articles: solution_articles, scope: 'GROUP')
      handler = described_class.new(articles: solution_articles, params: params)
      expected_payload = handler.send(:article_suggestions_payload)
      post_message_double = double('PostMessage')
      allow(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: expected_payload).and_return(post_message_double)

      expect(post_message_double).to receive(:call)
      handler.send(:post_article_suggestions_in_channel)
    end
  end

  describe '#public?' do
    it 'returns true' do
      solution_articles = create_articles(visibility: :anyone, size: 1)
      handler = described_class.new(articles: solution_articles, params: article_params(scope: 'GROUP'))
      expect(handler.send(:public?)).to be true
    end
  end

  describe '#scope' do
    it 'returns scope from channel_context' do
      solution_articles = create_articles(visibility: :anyone, size: 1)
      handler = described_class.new(articles: solution_articles, params: article_params(scope: 'GROUP'))
      expect(handler.send(:scope)).to eq('GROUP')
    end

    it 'returns DM when channel_context scope is DM' do
      solution_articles = create_articles(visibility: :anyone, size: 1)
      handler = described_class.new(articles: solution_articles, params: article_params(scope: 'DM'))
      expect(handler.send(:scope)).to eq('DM')
    end
  end

  describe '#article_suggestions_payload' do
    it 'returns article_suggestions.channel_payload' do
      solution_articles = create_articles(visibility: :anyone, size: 2)
      params = article_params(input_articles: solution_articles, scope: 'GROUP')
      handler = described_class.new(articles: solution_articles, params: params)
      article_suggestions = handler.send(:article_suggestions)

      expect(handler.send(:article_suggestions_payload)).to eq(article_suggestions.channel_payload)
    end
  end
end

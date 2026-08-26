# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Portal::Handlers::SolutionArticleHandler, type: :unit do
  let(:article1) do
    double('Article',
      id: 1,
      title: 'Sample Article',
      direct_url: 'https://example.com/article/1',
      external?: false)
  end

  let(:external_article_data) do
    {
      id_at_source: 'ext-123',
      title_text: 'External Article',
      document_uri: 'https://external.com/article',
      source_type: 'external'
    }
  end

  let(:response_data) do
    {
      message_id: 'm123',
      conversation_id: 'c456',
      intent_meta: {
        summarized_content: 'This is a summary.',
        articles: [external_article_data]
      }
    }
  end

  let(:params) { { message_id: 'm123', fallback_search_required: false, responses: [response_data] } }

  subject { described_class.new(params, {}) }

  describe '#mime_type' do
    it 'returns text/md' do
      expect(subject.mime_type).to eq('text/md')
    end
  end

  describe '#content' do
    it 'builds structured content hash' do
      content = subject.send(:content)
      expect(content[:summary_text]).to eq('This is a summary.')
      expect(content[:type]).to eq('message')
      expect(content[:items]).to eq([])
    end
  end

  describe '#extract_sources' do
    context 'when internal articles are present' do
      before do
        service_double = instance_double(ServiceBot::Intents::SolutionArticles)
        allow(ServiceBot::Intents::SolutionArticles).to receive(:new).and_return(service_double)
        allow(service_double).to receive(:process).and_return([article1])
        allow(subject).to receive(:articles_payload).and_return([])
      end

      it 'returns source metadata for internal articles' do
        sources = subject.extract_sources
        expect(sources.length).to eq(1)
        expect(sources.first).to include(
          id: 1,
          title: 'Sample Article',
          url: 'https://example.com/article/1',
          is_external: false
        )
      end
    end

    context 'when external articles are present' do
      before do
        service_double = instance_double(ServiceBot::Intents::SolutionArticles)
        allow(ServiceBot::Intents::SolutionArticles).to receive(:new).and_return(service_double)
        allow(service_double).to receive(:process).and_return([])
      end

      it 'returns source metadata for external articles' do
        sources = subject.extract_sources
        expect(sources.length).to eq(1)
        expect(sources.first).to include(
          id: 'ext-123',
          title: 'External Article',
          url: 'https://external.com/article',
          is_external: true
        )
      end
    end

    context 'when both internal and external articles are present' do
      before do
        service_double = instance_double(ServiceBot::Intents::SolutionArticles)
        allow(ServiceBot::Intents::SolutionArticles).to receive(:new).and_return(service_double)
        allow(service_double).to receive(:process).and_return([article1])
      end

      it 'returns combined source metadata' do
        sources = subject.extract_sources
        expect(sources.length).to eq(2)

        internal_article = sources.find { |s| s[:is_external] == false }
        external_article = sources.find { |s| s[:is_external] == true }

        expect(internal_article).to include(
          id: 1,
          title: 'Sample Article',
          url: 'https://example.com/article/1',
          is_external: false
        )

        expect(external_article).to include(
          id: 'ext-123',
          title: 'External Article',
          url: 'https://external.com/article',
          is_external: true
        )
      end
    end

    context 'when no articles are found' do
      before do
        service_double = instance_double(ServiceBot::Intents::SolutionArticles)
        allow(ServiceBot::Intents::SolutionArticles).to receive(:new).and_return(service_double)
        allow(service_double).to receive(:process).and_return(nil)

        # Clear external articles
        allow(subject).to receive(:articles_payload).and_return([])
      end

      it 'returns an empty array' do
        expect(subject.extract_sources).to eq([])
      end
    end
  end

  describe '#internal_articles' do
    it 'calls ServiceBot::Intents::SolutionArticles with enriched response' do
      enriched_response = response_data.merge(limit: 1, conversation_id: 'c456', message_id: 'm123')
      service_double = instance_double(ServiceBot::Intents::SolutionArticles)
      allow(ServiceBot::Intents::SolutionArticles).to receive(:new).with(enriched_response).and_return(service_double)
      expect(service_double).to receive(:process)
      subject.send(:internal_articles)
    end

    it 'returns empty array when process returns nil' do
      service_double = instance_double(ServiceBot::Intents::SolutionArticles)
      allow(ServiceBot::Intents::SolutionArticles).to receive(:new).and_return(service_double)
      allow(service_double).to receive(:process).and_return(nil)

      expect(subject.send(:internal_articles)).to eq([])
    end
  end

  describe '#external_articles' do
    it 'processes external articles from articles_payload' do
      external_articles = subject.send(:external_articles)

      expect(external_articles.length).to eq(1)
      expect(external_articles.first.id).to eq('ext-123')
      expect(external_articles.first.title).to eq('External Article')
      expect(external_articles.first.external?).to be true
      expect(external_articles.first.direct_url).to eq('https://external.com/article')
    end

    it 'returns empty array when no external articles' do
      allow(subject).to receive(:articles_payload).and_return([])

      expect(subject.send(:external_articles)).to eq([])
    end

    it 'filters out non-external articles' do
      mixed_articles = [
        { source_type: 'external', id_at_source: 'ext-1', title_text: 'External', document_uri: 'https://ext.com' },
        { source_type: 'internal', id_at_source: 'int-1', title_text: 'Internal', document_uri: 'https://int.com' }
      ]
      allow(subject).to receive(:articles_payload).and_return(mixed_articles)

      external_articles = subject.send(:external_articles)

      expect(external_articles.length).to eq(1)
      expect(external_articles.first.id).to eq('ext-1')
    end
  end

  describe '#articles_payload' do
    it 'returns articles from intent_meta' do
      expect(subject.send(:articles_payload)).to eq([external_article_data])
    end

    it 'returns empty array when no articles' do
      response_data[:intent_meta][:articles] = nil
      subject = described_class.new(params, {})

      expect(subject.send(:articles_payload)).to eq([])
    end
  end

  describe '#summary_text' do
    it 'returns the summarized_content from intent_meta' do
      expect(subject.send(:summary_text)).to eq('This is a summary.')
    end
  end
end

# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Portal::Handlers::KnowledgeSourceHandler, type: :unit do
  let(:template_params) { { message: 'FAQ answer' } }
  let(:article) do
    article_double = double('Solution::Article')
    allow(article_double).to receive(:id).and_return(101)
    allow(article_double).to receive(:direct_url).and_return('/solutions/101')
    article_double
  end
  let(:solution_article_annotation) do
    {
      type: 'solution_article',
      show_reference: true,
      data: { id: 101, label: 'How to reset password' }
    }
  end
  let(:reference_link_annotation) do
    {
      type: 'reference_link',
      show_reference: true,
      data: { id: 'ref-1', label: 'External doc', url: '/docs/guide' }
    }
  end
  let(:file_annotation) do
    {
      type: 'file',
      show_reference: true,
      data: { id: 'file-1', label: 'PDF Guide', url: '/files/file.pdf' }
    }
  end

  let(:params) do
    {
      message_id: 'msg-1',
      responses: [{
        message_id: 'resp-1',
        conversation_id: 'conv-1',
        annotations: [solution_article_annotation, reference_link_annotation, file_annotation]
      }]
    }
  end

  subject { described_class.new(params, template_params) }

  before do
    articles_finder = double('exclude_archived_scope')
    allow(articles_finder).to receive(:find_by) do |args|
      (args[:id] == 101) ? article : nil
    end
    solution_articles_scope = double('solution_articles')
    allow(solution_articles_scope).to receive(:exclude_archived_ws).and_return(articles_finder)

    account_double = double(Account, solution_articles: solution_articles_scope)
    allow(Account).to receive(:current).and_return(account_double)
  end

  describe 'IntentHandlerRegistry' do
    it 'maps :knowledge_source template to KnowledgeSourceHandler' do
      expect(ServiceBot::Portal::IntentHandlerRegistry.fetch(:knowledge_source)).to eq(described_class)
    end
  end

  describe '#mime_type' do
    it 'returns text/md' do
      expect(subject.mime_type).to eq('text/md')
    end
  end

  describe '#extract_sources' do
    it 'returns sources for solution_article, reference_link, and file annotations' do
      sources = subject.extract_sources

      expect(sources.size).to eq(3)

      solution_source = sources.find { |s| s[:id] == 101 }
      expect(solution_source).to eq(
        id: 101,
        title: 'How to reset password',
        url: '/solutions/101'
      )

      ref_source = sources.find { |s| s[:id] == 'ref-1' }
      expect(ref_source).to eq(
        id: 'ref-1',
        title: 'External doc',
        url: '/docs/guide'
      )

      file_source = sources.find { |s| s[:id] == 'file-1' }
      expect(file_source).to eq(
        id: 'file-1',
        title: 'PDF Guide',
        url: '/files/file.pdf'
      )
    end

    context 'when solution_article has no matching article' do
      before do
        articles_finder = double('exclude_archived_scope')
        allow(articles_finder).to receive(:find_by).and_return(nil)

        solution_articles_scope = double('solution_articles')
        allow(solution_articles_scope).to receive(:exclude_archived_ws).and_return(articles_finder)

        account_double = double(Account, solution_articles: solution_articles_scope)
        allow(Account).to receive(:current).and_return(account_double)
      end

      it 'returns source with empty url for solution_article' do
        params[:responses][0][:annotations] = [solution_article_annotation]
        sources = subject.extract_sources

        expect(sources.size).to eq(1)
        expect(sources.first).to eq(
          id: 101,
          title: 'How to reset password',
          url: ''
        )
      end
    end

    context 'when annotation type is unknown' do
      before do
        params[:responses][0][:annotations] = [{ type: 'unknown_type', data: { id: 1 } }]
      end

      it 'filters out the annotation and returns empty sources' do
        expect(subject.extract_sources).to eq([])
      end
    end

    context 'when annotation data is nil' do
      before do
        params[:responses][0][:annotations] = [
          { type: 'solution_article', data: nil },
          { type: 'reference_link', data: nil },
          { type: 'file', data: nil }
        ]
      end

      it 'filters out annotations with blank data and returns empty sources' do
        expect(subject.extract_sources).to eq([])
      end
    end

    context 'when annotation data is empty hash' do
      before do
        params[:responses][0][:annotations] = [{ type: 'reference_link', data: {} }]
      end

      it 'filters out empty data annotations and returns empty sources' do
        expect(subject.extract_sources).to eq([])
      end
    end

    context 'when annotations array is empty' do
      before { params[:responses][0][:annotations] = [] }

      it 'returns empty array' do
        expect(subject.extract_sources).to eq([])
      end
    end

    context 'when annotations is nil' do
      before { params[:responses][0][:annotations] = nil }

      it 'returns empty array' do
        expect(subject.extract_sources).to eq([])
      end
    end

    context 'when show_reference is false' do
      before do
        params[:responses][0][:annotations] = [
          solution_article_annotation.merge(show_reference: false),
          reference_link_annotation.merge(show_reference: false)
        ]
      end

      it 'returns empty array' do
        expect(subject.extract_sources).to eq([])
      end
    end

    context 'when show_reference is missing' do
      before do
        params[:responses][0][:annotations] = [
          { type: 'solution_article', data: { id: 101, label: 'How to reset password' } }
        ]
      end

      it 'returns empty array' do
        expect(subject.extract_sources).to eq([])
      end
    end

    context 'when show_reference is true but type is nil' do
      before do
        params[:responses][0][:annotations] = [
          { show_reference: true, type: nil, data: { id: 101, label: 'How to reset password' } }
        ]
      end

      it 'filters out the annotation and returns empty sources without crashing' do
        expect { subject.extract_sources }.not_to raise_error
        expect(subject.extract_sources).to eq([])
      end
    end

    context 'when show_reference is true but type is an empty string' do
      before do
        params[:responses][0][:annotations] = [
          { show_reference: true, type: '', data: { id: 'ref-1', label: 'Some doc', url: '/docs' } }
        ]
      end

      it 'filters out the annotation and returns empty sources without crashing' do
        expect { subject.extract_sources }.not_to raise_error
        expect(subject.extract_sources).to eq([])
      end
    end

    context 'when annotations mix valid and type-less entries' do
      before do
        params[:responses][0][:annotations] = [
          { show_reference: true, type: nil, data: { id: 999, label: 'No type' } },
          { show_reference: true, type: '', data: { id: 998, label: 'Empty type' } },
          reference_link_annotation
        ]
      end

      it 'returns only the annotation with a valid type' do
        sources = subject.extract_sources

        expect(sources.size).to eq(1)
        expect(sources.first).to eq(id: 'ref-1', title: 'External doc', url: '/docs/guide')
      end
    end

    context 'when annotation is not a Hash' do
      before do
        params[:responses][0][:annotations] = [
          'invalid_string_annotation',
          123,
          nil,
          solution_article_annotation
        ]
      end

      it 'filters out non-Hash annotations and returns only valid sources' do
        sources = subject.extract_sources

        expect(sources.size).to eq(1)
        expect(sources.first).to eq(
          id: 101,
          title: 'How to reset password',
          url: '/solutions/101'
        )
      end
    end
  end

  describe '#build_payload' do
    it 'includes extracted sources in metadata' do
      payload = subject.build_payload

      expect(payload[:metadata][:sources].size).to eq(3)
      expect(payload[:metadata][:sources].first).to include(
        id: 101,
        title: 'How to reset password',
        url: '/solutions/101'
      )
    end
  end

  describe '#build_source_from_data' do
    it 'returns nil when data is blank' do
      expect(subject.send(:build_source_from_data, nil)).to be_nil
      expect(subject.send(:build_source_from_data, {})).to be_nil
    end

    it 'uses url override when provided' do
      data = { id: 1, label: 'Title', url: '/data-url' }
      result = subject.send(:build_source_from_data, data, url: '/override-url')

      expect(result).to eq(id: 1, title: 'Title', url: '/override-url')
    end

    it 'falls back to data[:url] when url override is blank' do
      data = { id: 1, label: 'Title', url: '/data-url' }
      result = subject.send(:build_source_from_data, data, url: nil)

      expect(result).to eq(id: 1, title: 'Title', url: '/data-url')
    end

    it 'defaults url to empty string when both override and data url are blank' do
      data = { id: 1, label: 'Title' }
      result = subject.send(:build_source_from_data, data)

      expect(result).to eq(id: 1, title: 'Title', url: '')
    end
  end
end

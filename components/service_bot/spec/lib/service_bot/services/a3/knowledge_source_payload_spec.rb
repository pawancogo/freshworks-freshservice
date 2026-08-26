# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::Services::A3::KnowledgeSourcePayload, type: :unit do
  let(:params) do
    {
      product_ticket_id: 'pt-1',
      intent_params: {
        messages: [
          {
            message_content: { content: '<p>Answer text</p>' },
            annotations: annotations
          }
        ]
      },
      metadata: { channel_context: { conversation_id: 'c1' } }
    }.with_indifferent_access
  end

  let(:annotations) { [] }

  let(:articles_chain) do
    chain = double('SA::Relation')
    allow(chain).to receive(:exclude_archived_ws).and_return(chain)
    allow(chain).to receive(:find_by).with(id: 42).and_return(article_record)
    chain
  end

  let(:article_record) { double('SolutionArticle', direct_url: 'https://kb.example/articles/42') }

  let(:account) do
    instance_double(Account, solution_articles: articles_chain)
  end

  before { allow(Account).to receive(:current).and_return(account) }

  describe '#payload' do
    context 'with mixed annotation types' do
      let(:annotations) do
        [
          { type: 'solution_article', show_reference: true, data: { id: 42, label: 'KB Item' } },
          { type: 'reference_link', show_reference: true, data: { id: 'r1', label: 'Doc', url: 'https://ref.example/x' } },
          { type: 'file', show_reference: true, data: { id: 'f1', label: 'File', url: nil } },
          { type: 'unknown', show_reference: true, data: { id: 1 } }
        ]
      end

      it 'returns message plus sources from solution, reference, and file handlers; drops unknown types' do
        out = described_class.new(params: params).payload

        expect(out[:message]).to be_a(String)
        expect(out[:message].downcase).to include('answer')

        sources = out[:sources]
        expect(sources.length).to eq(3)

        article_src = sources.find { |s| s[:id] == 42 }
        expect(article_src[:title]).to eq('KB Item')
        expect(article_src[:url]).to eq('https://kb.example/articles/42')

        link_src = sources.find { |s| s[:id] == 'r1' }
        expect(link_src[:url]).to eq('https://ref.example/x')

        file_src = sources.find { |s| s[:id] == 'f1' }
        expect(file_src[:url]).to eq('') # line 46: url || ''

        expect(sources.map(&:to_s).join).not_to include('unknown')
      end
    end

    context 'when show_reference is not true' do
      let(:annotations) do
        [
          { type: 'solution_article', show_reference: false, data: { id: 42, label: 'Hidden' } },
          { type: 'reference_link', data: { id: 'r1', label: 'Also hidden', url: 'https://ref.example/x' } }
        ]
      end

      it 'returns no sources' do
        out = described_class.new(params: params).payload
        expect(out[:sources]).to eq([])
      end
    end

    context 'when solution article is missing in the DB' do
      let(:annotations) do
        [{ type: 'solution_article', show_reference: true, data: { id: 99, label: 'Gone' } }]
      end

      let(:articles_chain) do
        chain = double('SA::Relation')
        allow(chain).to receive(:exclude_archived_ws).and_return(chain)
        allow(chain).to receive(:find_by).with(id: 99).and_return(nil)
        chain
      end

      it 'still emits a source with empty url (article&.direct_url)' do
        out = described_class.new(params: params).payload
        expect(out[:sources].first[:url]).to eq('')
      end
    end
  end
end

# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Services::TicketReplyFormatter, type: :unit do
  describe '#add_heading' do
    it 'adds heading with strong text' do
      formatter = described_class.new
      result = formatter.add_heading('Test Heading').to_html
      expect(result).to eq('<p><strong>Test Heading</strong></p>')
    end
  end

  describe '#add_paragraph' do
    it 'adds paragraph with text' do
      formatter = described_class.new
      result = formatter.add_paragraph('Test text').to_html
      expect(result).to eq('<p>Test text</p>')
    end
  end

  describe '#add_formatted_content' do
    it 'converts newlines to br tags' do
      formatter = described_class.new
      result = formatter.add_formatted_content("Line 1\nLine 2\r\nLine 3").to_html
      expect(result).to eq('<p>Line 1<br>Line 2<br>Line 3</p>')
    end
  end

  describe '#add_citations' do
    context 'when suggested_articles are present' do
      it 'adds citation links for suggested articles' do
        article = double('Article', direct_url: 'https://example.com/article', title: 'Article Title')
        formatter = described_class.new
        formatter.add_citations([article], [])
        result = formatter.to_html

        expect(result).to include(I18n.t('answer_bot.templates.view_sources'))
        expect(result).to include('https://example.com/article')
        expect(result).to include('Article Title')
      end
    end

    context 'when external_articles are present' do
      it 'adds citation links for external articles' do
        external_article = { document_uri: 'https://external.com/doc', title_text: 'External Doc' }
        formatter = described_class.new
        formatter.add_citations([], [external_article])
        result = formatter.to_html

        expect(result).to include('https://external.com/doc')
        expect(result).to include('External Doc')
      end
    end

    it 'handles both suggested and external articles' do
      article = double('Article', direct_url: 'https://example.com/article', title: 'Article Title')
      external_article = { document_uri: 'https://external.com/doc', title_text: 'External Doc' }
      formatter = described_class.new
      formatter.add_citations([article], [external_article])
      result = formatter.to_html
      expect(result).to include('Article Title')
      expect(result).to include('External Doc')
    end
  end

  describe '#add_field_map' do
    it 'adds fields with labels and values' do
      label_value_map = [
        { label: 'Name', value: 'John Doe' },
        { label: 'Email', value: 'john@example.com' }
      ]
      formatter = described_class.new
      formatter.add_field_map(label_value_map)
      result = formatter.to_html
      expect(result).to include('<strong>Name:</strong><br>John Doe')
      expect(result).to include('<strong>Email:</strong><br>john@example.com')
    end
  end

  describe '#add_articles' do
    context 'when article has no description' do
      it 'does not include description or full article link' do
        article = double('Article',
          direct_url: 'https://example.com/article',
          title: 'Test Article',
          description: nil
        )
        allow(article).to receive(:description).and_return(nil)
        allow(article.description).to receive(:present?).and_return(false)
        formatter = described_class.new
        formatter.add_articles([article], {})
        result = formatter.to_html

        expect(result).to include('Test Article')
        expect(result).not_to include(I18n.t('answer_bot.templates.read_full_article'))
      end
    end

    context 'when article has short description and is not external' do
      it 'does not include full article link' do
        article = double('Article',
          direct_url: 'https://example.com/article',
          title: 'Test Article',
          description: 'Short description',
          desc_un_html: 'Short description',
          external?: false
        )
        formatter = described_class.new
        formatter.add_articles([article], {})
        result = formatter.to_html

        expect(result).to include('Short description')
        expect(result).not_to include(I18n.t('answer_bot.templates.read_full_article'))
      end
    end

    context 'when article has description' do
      it 'includes description and full article link for external articles' do
        article = double('Article',
          direct_url: 'https://example.com/article',
          title: 'Test Article',
          description: 'A' * 300,
          desc_un_html: 'A' * 300,
          external?: true
        )
        formatter = described_class.new
        formatter.add_articles([article], { trace_id: 'trace123', conversation_id: 'conv123' })
        result = formatter.to_html

        expect(result).to include('Test Article')
        expect(result).to include(I18n.t('answer_bot.templates.read_full_article'))
      end

      it 'includes full article link for long descriptions' do
        article = double('Article',
          direct_url: 'https://example.com/article',
          title: 'Test Article',
          description: 'A' * 300,
          desc_un_html: 'A' * 300,
          external?: false
        )
        formatter = described_class.new
        formatter.add_articles([article], { trace_id: 'trace123', conversation_id: 'conv123' })
        result = formatter.to_html

        expect(result).to include(I18n.t('answer_bot.templates.read_full_article'))
        expect(result).to include('trace_id=trace123')
        expect(result).to include('conversation_id=conv123')
      end
    end
  end

  describe '#add_service_items' do
    context 'when item is a hash' do
      it 'creates link with url' do
        item = { url: 'https://catalog.com/item', name: 'Service Item', short_description: 'Description', cost: '100', currency_symbol: '$' }
        formatter = described_class.new
        formatter.add_service_items([item], trace_id: 'trace123')
        result = formatter.to_html

        expect(result).to include('href="https://catalog.com/item?trace_id=trace123"')
        expect(result).to include('Service Item')
      end

      it 'shows name without link when url is nil' do
        item = { url: nil, name: 'Service Item', short_description: nil, cost: nil, currency_symbol: nil }
        formatter = described_class.new
        formatter.add_service_items([item], trace_id: 'trace123')
        result = formatter.to_html

        expect(result).to include('Service Item')
        expect(result).not_to include('<a href')
      end
    end

    context 'when item is an object with methods' do
      it 'uses object methods to get attributes' do
        item = double('CatalogItem',
          catalog_item_url: 'https://catalog.com/object-item',
          name: 'Object Service Item',
          short_description: 'Object Description',
          cost: '200'
        )
        allow(item).to receive(:[]).with(:currency_symbol).and_return('€')

        formatter = described_class.new
        formatter.add_service_items([item], trace_id: 'trace456')
        result = formatter.to_html

        expect(result).to include('href="https://catalog.com/object-item?trace_id=trace456"')
        expect(result).to include('Object Service Item')
        expect(result).to include('Object Description')
        expect(result).to include('💰 €200')
      end
    end

    context 'when short_description is present' do
      it 'includes short description' do
        item = { url: 'https://catalog.com/item', name: 'Service Item', short_description: 'Short desc', cost: nil, currency_symbol: nil }
        formatter = described_class.new
        formatter.add_service_items([item], trace_id: 'trace123')
        result = formatter.to_html

        expect(result).to include('Short desc')
      end
    end

    context 'when cost and currency_symbol are present' do
      it 'includes formatted cost with symbol' do
        item = { url: nil, name: 'Item', short_description: nil, cost: '100', currency_symbol: '$' }
        formatter = described_class.new
        formatter.add_service_items([item], trace_id: 'trace123')
        result = formatter.to_html

        expect(result).to include('💰 $100')
      end
    end

    context 'when only cost is present' do
      it 'includes cost without symbol' do
        item = { url: nil, name: 'Item', short_description: nil, cost: '100', currency_symbol: nil }
        formatter = described_class.new
        formatter.add_service_items([item], trace_id: 'trace123')
        result = formatter.to_html

        expect(result).to include('💰 100')
        expect(result).not_to include('$100')
      end
    end
  end

  describe 'private methods' do
    describe '#build_article_url' do
      let(:formatter) { described_class.new }

      it 'returns direct_url for external articles' do
        article = double('Article', direct_url: 'https://external.com/article', external?: true)
        url = formatter.send(:build_article_url, article, {})
        expect(url).to eq('https://external.com/article')
      end

      it 'adds trace_id and conversation_id when both present' do
        article = double('Article', direct_url: 'https://example.com/article', external?: false)
        url = formatter.send(:build_article_url, article, { trace_id: 'trace123', conversation_id: 'conv123' })
        expect(url).to eq('https://example.com/article?trace_id=trace123&conversation_id=conv123')
      end

      it 'returns direct_url when trace_id is missing' do
        article = double('Article', direct_url: 'https://example.com/article', external?: false)
        url = formatter.send(:build_article_url, article, { conversation_id: 'conv123' })
        expect(url).to eq('https://example.com/article')
      end

      it 'returns direct_url when conversation_id is missing' do
        article = double('Article', direct_url: 'https://example.com/article', external?: false)
        url = formatter.send(:build_article_url, article, { trace_id: 'trace123' })
        expect(url).to eq('https://example.com/article')
      end

      it 'returns direct_url when both are missing' do
        article = double('Article', direct_url: 'https://example.com/article', external?: false)
        url = formatter.send(:build_article_url, article, {})
        expect(url).to eq('https://example.com/article')
      end
    end
  end
end

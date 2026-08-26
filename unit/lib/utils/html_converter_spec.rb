# frozen_string_literal: true

module Helpdesk
  module HtmlSanitizer
    def self.clean(html)
      html.to_s.gsub(%r{<script[^>]*>.*?</script>}mi, '')
           .gsub(%r{<style[^>]*>.*?</style>}mi, '')
    end

    def self.plain(html)
      html.to_s.gsub(/<[^>]+>/, '')
    end
  end
end

require "#{ROOT}/lib/utils/html_converter"

RSpec.describe Utils::HtmlConverter, type: :unit do
  let(:test_class) do
    Class.new do
      include Utils::HtmlConverter
    end
  end

  let(:converter) { test_class.new }

  describe '#html_to_plain_text' do
    context 'with simple HTML content' do
      it 'converts basic HTML tags to plain text' do
        html = '<p>Hello World</p>'
        result = converter.html_to_plain_text(html)
        expect(result).to eq('Hello World')
      end

      it 'removes anchor tags but keeps text' do
        html = '<a href="#">Link text</a>'
        result = converter.html_to_plain_text(html)
        expect(result).to eq('Link text')
      end
    end

    context 'with complex nested HTML' do
      it 'converts nested HTML tags to plain text' do
        html = '<div><p><b>Bold</b> and <i>italic</i></p></div>'
        result = converter.html_to_plain_text(html)
        expect(result).to eq('Bold and italic')
      end

      it 'handles multiple paragraphs' do
        html = '<p>First paragraph</p><p>Second paragraph</p>'
        result = converter.html_to_plain_text(html)
        expect(result).to be_a(String)
        expect(result).to include('First paragraph')
        expect(result).to include('Second paragraph')
      end

      it 'handles lists' do
        html = '<ul><li>Item 1</li><li>Item 2</li></ul>'
        result = converter.html_to_plain_text(html)
        expect(result).to include('Item 1')
        expect(result).to include('Item 2')
      end
    end

    context 'with special HTML entities' do
      it 'replaces &nbsp; with regular space' do
        html = 'Hello&nbsp;World'
        result = converter.html_to_plain_text(html)
        expect(result).to eq('Hello World')
      end

      it 'handles mixed &nbsp; and regular spaces' do
        html = 'Hello &nbsp; World'
        result = converter.html_to_plain_text(html)
        expect(result).to eq('Hello   World')
      end
    end

    context 'with whitespace' do
      it 'strips leading whitespace' do
        html = '   <p>Hello World</p>'
        result = converter.html_to_plain_text(html)
        expect(result).to eq('Hello World')
      end

      it 'strips both leading and trailing whitespace' do
        html = '   <p>Hello World</p>   '
        result = converter.html_to_plain_text(html)
        expect(result).to eq('Hello World')
      end

      it 'strips newlines and extra spaces' do
        html = "\n\n<p>Hello World</p>\n\n"
        result = converter.html_to_plain_text(html)
        expect(result).to eq('Hello World')
      end
    end

    context 'with dangerous/malicious content' do
      it 'removes script tags' do
        html = '<script>alert("XSS")</script><p>Safe content</p>'
        result = converter.html_to_plain_text(html)
        expect(result).not_to include('alert')
        expect(result).not_to include('script')
        expect(result).to include('Safe content')
      end

      it 'removes style tags' do
        html = '<style>body { color: red; }</style><p>Content</p>'
        result = converter.html_to_plain_text(html)
        expect(result).not_to include('color')
        expect(result).not_to include('style')
        expect(result).to include('Content')
      end

      it 'sanitizes event handlers' do
        html = '<p onclick="alert(\'XSS\')">Click me</p>'
        result = converter.html_to_plain_text(html)
        expect(result).not_to include('onclick')
        expect(result).to include('Click me')
      end
    end

    context 'with edge cases' do
      it 'handles empty string' do
        html = ''
        result = converter.html_to_plain_text(html)
        expect(result).to eq('')
      end

      it 'handles plain text without HTML tags' do
        html = 'Just plain text'
        result = converter.html_to_plain_text(html)
        expect(result).to eq('Just plain text')
      end

      it 'handles HTML with only whitespace and nbsp' do
        html = '&nbsp; &nbsp;'
        result = converter.html_to_plain_text(html)
        expect(result).to eq('   ')
      end

      it 'handles HTML comments' do
        html = '<!-- This is a comment --><p>Visible text</p>'
        result = converter.html_to_plain_text(html)
        expect(result).not_to include('comment')
        expect(result).to include('Visible text')
      end

      it 'handles self-closing tags' do
        html = '<p>Line 1<br/>Line 2</p>'
        result = converter.html_to_plain_text(html)
        expect(result).to be_a(String)
        expect(result).to include('Line 1')
        expect(result).to include('Line 2')
      end
    end

    context 'with real-world scenarios' do
      it 'converts rich text editor content' do
        html = '<div><h1>Title</h1><p>This is a <b>bold</b> statement with a <a href="#">link</a>.</p></div>'
        result = converter.html_to_plain_text(html)
        expect(result).to include('Title')
        expect(result).to include('bold')
        expect(result).to include('statement')
        expect(result).to include('link')
        expect(result).not_to include('<')
        expect(result).not_to include('>')
      end

      it 'converts email-style HTML' do
        html = '<html><body><p>Dear User,</p><p>This is an email with&nbsp;non-breaking spaces.</p></body></html>'
        result = converter.html_to_plain_text(html)
        expect(result).to include('Dear User')
        expect(result).to include('email with non-breaking spaces')
        expect(result).not_to include('&nbsp;')
      end

      it 'handles table content' do
        html = '<table><tr><td>Cell 1</td><td>Cell 2</td></tr></table>'
        result = converter.html_to_plain_text(html)
        expect(result).to include('Cell 1')
        expect(result).to include('Cell 2')
      end

      it 'handles form elements' do
        html = '<form><input type="text" value="Input value"/><button>Submit</button></form>'
        result = converter.html_to_plain_text(html)
        expect(result).to be_a(String)
      end
    end

    context 'with UTF-8 and special characters' do
      it 'preserves UTF-8 characters' do
        html = '<p>Hello 世界 🌍</p>'
        result = converter.html_to_plain_text(html)
        expect(result).to include('世界')
        expect(result).to include('🌍')
      end

      it 'handles HTML entities for special characters' do
        html = '<p>&lt;tag&gt; &amp; &quot;quoted&quot;</p>'
        result = converter.html_to_plain_text(html)
        expect(result).to be_a(String)
      end

      it 'handles accented characters' do
        html = '<p>Café résumé naïve</p>'
        result = converter.html_to_plain_text(html)
        expect(result).to eq('Café résumé naïve')
      end
    end
  end
end

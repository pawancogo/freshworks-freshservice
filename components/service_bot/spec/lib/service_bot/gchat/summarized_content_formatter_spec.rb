# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Gchat::SummarizedContentFormatter, type: :unit do
  describe '.call' do
    context 'when text is blank' do
      it 'returns nil unchanged' do
        expect(described_class.call(nil)).to be_nil
      end

      it 'returns empty string unchanged' do
        expect(described_class.call('')).to eq('')
      end

      it 'returns whitespace-only string unchanged' do
        expect(described_class.call('   ')).to eq('   ')
      end
    end

    context 'when text contains **double-asterisk** bold markers' do
      it 'wraps the bold segment in HTML font+b tags' do
        result = described_class.call('Hello **world** today')
        expect(result).to include("<font color='#000000'><b>world</b></font>")
        expect(result).to include('Hello ')
        expect(result).to include(' today')
      end

      it 'handles multiple bold segments' do
        result = described_class.call('**first** and **second**')
        expect(result).to include("<font color='#000000'><b>first</b></font>")
        expect(result).to include("<font color='#000000'><b>second</b></font>")
      end

      it 'escapes HTML special characters inside bold' do
        result = described_class.call('**<script>alert("xss")</script>**')
        expect(result).to include('&lt;script&gt;')
        expect(result).not_to include('<script>')
      end

      it 'handles multiline double-asterisk spans' do
        result = described_class.call("**line one\nline two**")
        expect(result).to include("<font color='#000000'><b>")
        expect(result).to include("line one\nline two")
      end
    end

    context 'when text contains *single-asterisk* bold markers (non-bold in markdown)' do
      it 'wraps the single-asterisk inline segment in bold tags' do
        result = described_class.call('Hello *world* today')
        expect(result).to include("<font color='#000000'><b>world</b></font>")
      end

      it 'does not match across newlines for single-asterisk' do
        result = described_class.call("*line one\nline two*")
        expect(result).not_to include('<b>line one')
      end
    end

    context 'when text has no bold markers' do
      it 'returns the text unchanged' do
        text = 'Just plain text without any markers'
        expect(described_class.call(text)).to eq(text)
      end
    end

    context 'TITLE_COLOR constant' do
      it 'uses black (#000000) for bold text color' do
        result = described_class.call('**bold**')
        expect(result).to include("color='#000000'")
      end
    end
  end
end

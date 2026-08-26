# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3::HtmlToPlainText, type: :unit do
  describe '.sanitize' do
    it 'returns empty string for blank input' do
      expect(described_class.sanitize(nil)).to eq('')
      expect(described_class.sanitize('')).to eq('')
    end

    it 'converts br and p to newlines and strips tags' do
      html = '<p>I can help you with that. There is a standard catalog item available: “Dell Monitor – Request for a new 22 inch Dell monitor.”<br>Would you like:<br>1) More information about this Dell monitor, or<br>2) To place a request for a new Dell 22 inch monitor?</p>'
      out = described_class.sanitize(html)
      expect(out).not_to include('<p>')
      expect(out).not_to include('<br')
      expect(out).to include('I can help you with that.')
      expect(out).to include('Would you like:')
    end

    it 'strips strong and preserves inner text' do
      html = '<p>Search for <strong>Adobe Photoshop CS6</strong> in the portal.</p>'
      out = described_class.sanitize(html)
      expect(out).not_to include('<')
      expect(out).to include('Adobe Photoshop CS6')
    end
  end
end

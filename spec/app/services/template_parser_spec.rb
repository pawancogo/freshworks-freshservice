# frozen_string_literal: true

require 'spec_helper'

RSpec.describe TemplateParser, type: :service do
  let(:item) { double }
  let(:content_html) { '<p>Hello, {{ name }}!</p>' }

  describe '#placeholder_hash' do
    it 'raises NotImplementedError' do
      parser = TemplateParser.new(item, content_html)
      expect { parser.send(:placeholder_hash) }.to raise_error(NotImplementedError)
    end
  end
end

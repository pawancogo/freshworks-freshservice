# frozen_string_literal: true

module ItilBusinessRuleCore
  module Concerns
    module EntityTransformerConcern
    end
  end
end

module Itil
  module StateTransitionUtils
    INLINE_IMG_HTML_TAG = /<img/
  end
end

require "#{ROOT}/components/task/lib/task/services/business_rule/serializers/base_serializer.rb"

RSpec.describe Task::Services::BusinessRule::Serializers::BaseSerializer, type: :unit do
  before do
    stub_const('RailsFullSanitizer', class_double('RailsFullSanitizer').as_stubbed_const)
    stub_const('Helpdesk::HtmlSanitizer', class_double('Helpdesk::HtmlSanitizer').as_stubbed_const)
  end
  let(:serializer) do
    Class.new(Task::Services::BusinessRule::Serializers::BaseSerializer) do
      def initialize
        @entity = nil
        @options = {}
      end
    end.new
  end

  describe '#normalize_description_html' do
    it 'returns value as-is when value is blank' do
      expect(serializer.send(:normalize_description_html, nil)).to be_nil
      expect(serializer.send(:normalize_description_html, '')).to eq('')
    end

    it 'returns value as-is when value is not a String' do
      expect(serializer.send(:normalize_description_html, 123)).to eq(123)
      expect(serializer.send(:normalize_description_html, [])).to eq([])
    end

    context 'when value matches INLINE_IMG_HTML_TAG' do
      it 'uses Helpdesk::HtmlSanitizer.clean and strips' do
        html = '<div><img src="x"/>a</div>'
        allow(Helpdesk::HtmlSanitizer).to receive(:clean).with(html).and_return('  a  ')
        expect(serializer.send(:normalize_description_html, html)).to eq('a')
      end
    end

    context 'when value does not match INLINE_IMG_HTML_TAG' do
      it 'uses RailsFullSanitizer.sanitize and strips' do
        html = '<div>hello</div>'
        allow(RailsFullSanitizer).to receive(:sanitize).with(html).and_return('  hello  ')
        result = serializer.send(:normalize_description_html, html)
        expect(RailsFullSanitizer).to have_received(:sanitize).with(html)
        expect(result).to eq('hello')
      end

      it 'handles nil return from sanitize' do
        html = '<div>test</div>'
        allow(RailsFullSanitizer).to receive(:sanitize).with(html).and_return(nil)
        result = serializer.send(:normalize_description_html, html)
        expect(result).to be_nil
      end
    end
  end
end

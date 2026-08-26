# frozen_string_literal: true
module Task
  module Services
    module BusinessRule
      module Serializers
        class BaseSerializer
        end
      end
    end
  end
end

require "#{ROOT}/components/task/lib/task/services/business_rule/serializers/params_serializer.rb"

RSpec.describe Task::Services::BusinessRule::Serializers::ParamsSerializer, type: :unit do
  before do
    stub_const('RailsFullSanitizer', class_double('RailsFullSanitizer').as_stubbed_const)
    stub_const('Helpdesk::HtmlSanitizer', class_double('Helpdesk::HtmlSanitizer').as_stubbed_const)
  end

  let(:params) { {} }
  let(:options) { {} }
  let(:serializer) { described_class.new(params: params, options: options) }

  describe '#initialize' do
    it 'initializes with params' do
      expect(serializer.params).to eq(params)
    end

    it 'initializes with options' do
      expect(serializer.instance_variable_get(:@options)).to eq(options)
    end

    it 'defaults options to empty hash when not provided' do
      serializer = described_class.new(params: params)
      expect(serializer.instance_variable_get(:@options)).to eq({})
    end
  end

  describe '#extract_field_value' do
    context 'when field exists in params' do
      let(:params) { { status: 'open', title: 'Test Task' } }

      it 'extracts field value and adds to result' do
        result = {}
        serializer.send(:extract_field_value, :status, result)

        expect(result['status']).to eq('open')
      end

      it 'converts field key to string' do
        result = {}
        serializer.send(:extract_field_value, :title, result)

        expect(result['title']).to eq('Test Task')
      end
    end

    context 'when field is :custom_field_attributes' do
      let(:params) { { custom_field: { 'cf_field1' => 'value1', 'cf_field2' => 'value2' } } }

      it 'extracts custom fields from params' do
        result = {}
        serializer.send(:extract_field_value, :custom_field_attributes, result)

        expect(result['cf_field1']).to eq('value1')
        expect(result['cf_field2']).to eq('value2')
      end

      it 'handles nil custom_fields' do
        params_without_custom = {}
        serializer = described_class.new(params: params_without_custom)
        result = {}

        serializer.send(:extract_field_value, :custom_field_attributes, result)

        expect(result).to be_empty
      end
    end

    context 'when field does not exist in params' do
      let(:params) { {} }

      it 'does not add anything to result' do
        result = {}
        serializer.send(:extract_field_value, :nonexistent_field, result)

        expect(result).to be_empty
      end
    end

    context 'when field is description or description_html' do
      before do
        stub_const('Itil::StateTransitionUtils::INLINE_IMG_HTML_TAG', /<img/)
      end

      context 'when field is description' do
        let(:params) { { description: '<div style="font-family: Arial;"><div>test</div></div>' } }

        it 'normalizes HTML value without inline images' do
          allow(RailsFullSanitizer).to receive(:sanitize).with(params[:description]).and_return('test')
          result = {}
          serializer.send(:extract_field_value, :description, result)
          expect(RailsFullSanitizer).to have_received(:sanitize).with(params[:description])
          expect(result['description']).to eq('test')
        end

        it 'normalizes HTML value with inline images using HtmlSanitizer' do
          params_with_img = { description: '<div><img src="test.jpg" />content</div>' }
          serializer = described_class.new(params: params_with_img)
          allow(Helpdesk::HtmlSanitizer).to receive(:clean).with(params_with_img[:description]).and_return('content')
          result = {}
          serializer.send(:extract_field_value, :description, result)
          expect(Helpdesk::HtmlSanitizer).to have_received(:clean).with(params_with_img[:description])
          expect(result['description']).to eq('content')
        end

        it 'handles blank description value' do
          params_blank = { description: nil }
          serializer = described_class.new(params: params_blank)
          result = {}
          serializer.send(:extract_field_value, :description, result)
          expect(result['description']).to be_nil
        end

        it 'handles empty string description value' do
          params_empty = { description: '' }
          serializer = described_class.new(params: params_empty)
          result = {}
          serializer.send(:extract_field_value, :description, result)
          expect(result['description']).to eq('')
        end
      end

      context 'when field is description_html' do
        let(:params) { { description_html: '<div style="color: red;"><div>test</div></div>' } }

        it 'normalizes HTML value without inline images' do
          allow(RailsFullSanitizer).to receive(:sanitize).with(params[:description_html]).and_return('test')
          result = {}
          serializer.send(:extract_field_value, :description_html, result)
          expect(RailsFullSanitizer).to have_received(:sanitize).with(params[:description_html])
          expect(result['description_html']).to eq('test')
        end

        it 'normalizes HTML value with inline images using HtmlSanitizer' do
          params_with_img = { description_html: '<div><img src="image.png" />text</div>' }
          serializer = described_class.new(params: params_with_img)
          allow(Helpdesk::HtmlSanitizer).to receive(:clean).with(params_with_img[:description_html]).and_return('text')
          result = {}
          serializer.send(:extract_field_value, :description_html, result)
          expect(Helpdesk::HtmlSanitizer).to have_received(:clean).with(params_with_img[:description_html])
          expect(result['description_html']).to eq('text')
        end
      end

      context 'when field is not description or description_html' do
        let(:params) { { title: 'Test Title' } }

        it 'does not normalize non-description fields' do
          result = {}
          serializer.send(:extract_field_value, :title, result)
          expect(result['title']).to eq('Test Title')
        end
      end
    end
  end

  describe '#normalize_description_html' do
    before do
      stub_const('Itil::StateTransitionUtils::INLINE_IMG_HTML_TAG', /<img/)
    end

    it 'returns value as-is when value is blank' do
      expect(serializer.send(:normalize_description_html, nil)).to be_nil
      expect(serializer.send(:normalize_description_html, '')).to eq('')
    end

    it 'returns value as-is when value is not a String' do
      expect(serializer.send(:normalize_description_html, 123)).to eq(123)
      expect(serializer.send(:normalize_description_html, [])).to eq([])
    end

    context 'when value contains inline images' do
      it 'uses HtmlSanitizer.clean for values with inline images' do
        html_with_img = '<div><img src="test.jpg" />content</div>'
        allow(Helpdesk::HtmlSanitizer).to receive(:clean).with(html_with_img).and_return('content')
        result = serializer.send(:normalize_description_html, html_with_img)
        expect(Helpdesk::HtmlSanitizer).to have_received(:clean).with(html_with_img)
        expect(result).to eq('content')
      end
    end

    context 'when value does not contain inline images' do
      it 'uses RailsFullSanitizer.sanitize for values without inline images' do
        html_without_img = '<div style="font-family: Arial;"><div>test</div></div>'
        allow(RailsFullSanitizer).to receive(:sanitize).with(html_without_img).and_return('test')
        result = serializer.send(:normalize_description_html, html_without_img)
        expect(RailsFullSanitizer).to have_received(:sanitize).with(html_without_img)
        expect(result).to eq('test')
      end
    end

    it 'strips whitespace from normalized value' do
      html = '<div>  test  </div>'
      allow(RailsFullSanitizer).to receive(:sanitize).with(html).and_return('  test  ')
      result = serializer.send(:normalize_description_html, html)
      expect(result).to eq('test')
    end

    it 'normalizes HTML with different formatting but same content' do
      html1 = '<div style="font-family: Arial;"><div dir="ltr">test</div></div>'
      html2 = '<div style="font-family: -apple-system,BlinkMacSystemFont,Segoe UI,Roboto,Helvetica Neue,Arial,sans-serif; font-size: 14px;"><div style="font-family: -apple-system,BlinkMacSystemFont,Segoe UI,Roboto,Helvetica Neue,Arial,sans-serif; font-size: 14px;"><div dir="ltr">test</div></div></div>'
      allow(RailsFullSanitizer).to receive(:sanitize).with(html1).and_return('test')
      allow(RailsFullSanitizer).to receive(:sanitize).with(html2).and_return('test')
      result1 = serializer.send(:normalize_description_html, html1)
      result2 = serializer.send(:normalize_description_html, html2)
      expect(result1).to eq('test')
      expect(result2).to eq('test')
      expect(result1).to eq(result2)
    end
  end

  describe '#extract_custom_field' do
    it 'extracts custom fields and adds to result' do
      values = { 'cf_field1' => 'value1', 'cf_field2' => 'value2' }
      result = {}

      serializer.send(:extract_custom_field, values, result)

      expect(result['cf_field1']).to eq('value1')
      expect(result['cf_field2']).to eq('value2')
    end

    it 'handles empty custom fields hash' do
      values = {}
      result = {}

      serializer.send(:extract_custom_field, values, result)

      expect(result).to be_empty
    end
  end
end

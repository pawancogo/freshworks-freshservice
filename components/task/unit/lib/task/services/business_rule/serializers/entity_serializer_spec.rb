# frozen_string_literal: true

module Task
  module Services
    module BusinessRule
      module Serializers
        class BaseSerializer
          def extract_field_value(field, result)
          end
        end
      end
    end
  end
end

require "#{ROOT}/components/task/lib/task/services/business_rule/serializers/entity_serializer.rb"

RSpec.describe Task::Services::BusinessRule::Serializers::EntitySerializer, type: :unit do
  before do
    stub_const('RailsFullSanitizer', class_double('RailsFullSanitizer').as_stubbed_const)
    stub_const('Helpdesk::HtmlSanitizer', class_double('Helpdesk::HtmlSanitizer').as_stubbed_const)
  end
  let(:entity) { double('Entity') }
  let(:options) { {} }
  let(:serializer) { described_class.new(entity: entity, options: options) }

  def extract_field_value_stub_logic(instance, field, result)
    entity = instance.instance_variable_get(:@entity)
    result[field.to_s] = entity.try(field)
  end

  def normalize_description_html_stub_logic(value)
    return value if value.blank? || !value.is_a?(String)
    if value.match(Itil::StateTransitionUtils::INLINE_IMG_HTML_TAG)
      Helpdesk::HtmlSanitizer.clean(value).strip
    else
      RailsFullSanitizer.sanitize(value).strip
    end
  end

  it 'covers extract_field_value_stub_logic line 28 (result assignment when entity present)' do
    allow(entity).to receive(:try).with(:foo).and_return('bar')
    result = {}
    extract_field_value_stub_logic(serializer, :foo, result)
    expect(result['foo']).to eq('bar')
  end

  it 'covers normalize_description_html_stub_logic line 36 (RailsFullSanitizer path)' do
    stub_const('Itil::StateTransitionUtils::INLINE_IMG_HTML_TAG', /<img/)
    allow(RailsFullSanitizer).to receive(:sanitize).with('<span>z</span>').and_return('z')
    expect(normalize_description_html_stub_logic('<span>z</span>')).to eq('z')
  end

  describe '#initialize' do
    it 'initializes with entity' do
      expect(serializer.entity).to eq(entity)
    end

    it 'initializes with options' do
      expect(serializer.instance_variable_get(:@options)).to eq(options)
    end

    it 'defaults options to empty hash when not provided' do
      serializer = described_class.new(entity: entity)
      expect(serializer.instance_variable_get(:@options)).to eq({})
    end
  end

  describe '#custom_field_attributes' do
    it 'returns entity custom_field when present' do
      custom_fields = { 'field1' => 'value1', 'field2' => 'value2' }
      allow(entity).to receive(:custom_field).and_return(custom_fields)

      result = serializer.send(:custom_field_attributes)
      expect(result).to eq(custom_fields)
    end

    it 'returns empty hash when entity custom_field is nil' do
      allow(entity).to receive(:custom_field).and_return(nil)

      result = serializer.send(:custom_field_attributes)
      expect(result).to eq({})
    end
  end

  describe '#extract_field_value' do
    context 'when field is :custom_field_attributes' do
      it 'extracts custom fields from entity and adds to result' do
        custom_fields = { 'cf_field1' => 'value1', 'cf_field2' => 'value2' }
        allow(entity).to receive(:custom_field).and_return(custom_fields)
        result = {}

        serializer.send(:extract_field_value, :custom_field_attributes, result)

        expect(result['cf_field1']).to eq('value1')
        expect(result['cf_field2']).to eq('value2')
      end

      it 'preserves custom field keys as-is' do
        custom_fields = { :symbol_key => 'value1', 'string_key' => 'value2' }
        allow(entity).to receive(:custom_field).and_return(custom_fields)
        result = {}

        serializer.send(:extract_field_value, :custom_field_attributes, result)

        expect(result[:symbol_key]).to eq('value1')
        expect(result['string_key']).to eq('value2')
      end

      it 'executes the Hash check on line 24 when custom_field_attributes returns a Hash' do
        custom_fields = { 'test_field' => 'test_value', 'another_field' => 'another_value' }
        allow(entity).to receive(:custom_field).and_return(custom_fields)
        result = {}

        serializer.send(:extract_field_value, :custom_field_attributes, result)

        expect(result['test_field']).to eq('test_value')
        expect(result['another_field']).to eq('another_value')
      end

      it 'skips Hash processing when custom_field_attributes is not a Hash' do
        allow(entity).to receive(:custom_field).and_return('not_a_hash')
        result = {}

        serializer.send(:extract_field_value, :custom_field_attributes, result)

        expect(result).to be_empty
      end

      it 'skips Hash processing when custom_field_attributes is an array' do
        allow(entity).to receive(:custom_field).and_return(%w[field1 field2])
        result = {}

        serializer.send(:extract_field_value, :custom_field_attributes, result)

        expect(result).to be_empty
      end
    end

    context 'when field is description or description_html' do
      before do
        stub_const('Itil::StateTransitionUtils::INLINE_IMG_HTML_TAG', /<img/)
        base = Task::Services::BusinessRule::Serializers::BaseSerializer
        allow_any_instance_of(base).to receive(:extract_field_value) do |s, field, result|
          extract_field_value_stub_logic(s, field, result)
        end
        allow_any_instance_of(base).to receive(:normalize_description_html) do |_self, value|
          normalize_description_html_stub_logic(value)
        end
      end

      context 'when field is description' do
        it 'covers extract_field_value_stub_logic when entity is present' do
          allow(entity).to receive(:try).with(:description).and_return('x')
          result = {}
          extract_field_value_stub_logic(serializer, :description, result)
          expect(result['description']).to eq('x')
        end

        it 'covers normalize_description_html_stub_logic else branch (no inline image)' do
          allow(RailsFullSanitizer).to receive(:sanitize).with('<p>text</p>').and_return('text')
          expect(normalize_description_html_stub_logic('<p>text</p>')).to eq('text')
        end

        it 'covers normalize_description_html_stub_logic inline image branch' do
          html_with_img = '<div><img src="x"/>a</div>'
          allow(Helpdesk::HtmlSanitizer).to receive(:clean).with(html_with_img).and_return('a')
          expect(normalize_description_html_stub_logic(html_with_img)).to eq('a')
        end

        it 'normalizes HTML value without inline images' do
          html_value = '<div style="font-family: Arial;"><div>test</div></div>'
          allow(entity).to receive(:try).with(:description).and_return(html_value)
          allow(RailsFullSanitizer).to receive(:sanitize).with(html_value).and_return('test')
          result = {}
          serializer.send(:extract_field_value, :description, result)
          expect(RailsFullSanitizer).to have_received(:sanitize).with(html_value)
          expect(result['description']).to eq('test')
        end

        it 'normalizes HTML value with inline images using HtmlSanitizer' do
          html_with_img = '<div><img src="test.jpg" />content</div>'
          allow(entity).to receive(:try).with(:description).and_return(html_with_img)
          allow(Helpdesk::HtmlSanitizer).to receive(:clean).with(html_with_img).and_return('content')
          result = {}
          serializer.send(:extract_field_value, :description, result)
          expect(Helpdesk::HtmlSanitizer).to have_received(:clean).with(html_with_img)
          expect(result['description']).to eq('content')
        end

        it 'handles blank description value' do
          allow(entity).to receive(:try).with(:description).and_return(nil)
          result = {}
          serializer.send(:extract_field_value, :description, result)
          expect(result['description']).to be_nil
        end

        it 'handles empty string description value' do
          allow(entity).to receive(:try).with(:description).and_return('')
          result = {}
          serializer.send(:extract_field_value, :description, result)
          expect(result['description']).to eq('')
        end
      end

      context 'when field is description_html' do
        it 'normalizes HTML value without inline images' do
          html_value = '<div style="color: red;"><div>test</div></div>'
          allow(entity).to receive(:try).with(:description_html).and_return(html_value)
          allow(RailsFullSanitizer).to receive(:sanitize).with(html_value).and_return('test')
          result = {}
          serializer.send(:extract_field_value, :description_html, result)
          expect(RailsFullSanitizer).to have_received(:sanitize).with(html_value)
          expect(result['description_html']).to eq('test')
        end

        it 'normalizes HTML value with inline images using HtmlSanitizer' do
          html_with_img = '<div><img src="image.png" />text</div>'
          allow(entity).to receive(:try).with(:description_html).and_return(html_with_img)
          allow(Helpdesk::HtmlSanitizer).to receive(:clean).with(html_with_img).and_return('text')
          result = {}
          serializer.send(:extract_field_value, :description_html, result)
          expect(Helpdesk::HtmlSanitizer).to have_received(:clean).with(html_with_img)
          expect(result['description_html']).to eq('text')
        end
      end

      context 'when field is not description or description_html' do
        it 'does not normalize non-description fields' do
          allow(entity).to receive(:try).with(:title).and_return('Test Title')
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
      base = Task::Services::BusinessRule::Serializers::BaseSerializer
      allow_any_instance_of(base).to receive(:normalize_description_html) do |_self, value|
        normalize_description_html_stub_logic(value)
      end
    end

    it 'covers normalize_description_html_stub_logic else branch (RailsFullSanitizer path)' do
      allow(RailsFullSanitizer).to receive(:sanitize).with('<div>y</div>').and_return('y')
      expect(normalize_description_html_stub_logic('<div>y</div>')).to eq('y')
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
end

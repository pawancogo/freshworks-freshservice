# frozen_string_literal: true

require 'spec_helper'

RSpec.describe FormService::Formula::ExpressionHelper, type: :unit do
  let(:helper_class) do
    Class.new do
      include FormService::Formula::ExpressionHelper
    end
  end

  let(:helper) { helper_class.new }

  describe '#convert_expr_to_liquid_in_fields_json' do
    it 'converts expression from evalserv to liquid format' do
      fields_json = [
        {
          'field_options' => {
            'formula' => 'true',
            'expr' => 'concat(#{name}, #{cost})'
          }
        }
      ]

      helper.convert_expr_to_liquid_in_fields_json(fields_json)

      expect(fields_json[0]['field_options']['expr']).to eq('concat({{name}}, {{cost}})')
    end

    it 'processes nested fields' do
      fields_json = [
        {
          'field_options' => { 'formula' => 'true', 'expr' => '#{field1}' },
          'fields' => [
            { 'field_options' => { 'formula' => 'true', 'expr' => '#{nested}' } }
          ]
        }
      ]

      helper.convert_expr_to_liquid_in_fields_json(fields_json)

      expect(fields_json[0]['field_options']['expr']).to eq('{{field1}}')
      expect(fields_json[0]['fields'][0]['field_options']['expr']).to eq('{{nested}}')
    end

    it 'handles nil input gracefully' do
      expect { helper.convert_expr_to_liquid_in_fields_json(nil) }.not_to raise_error
    end

    it 'handles non-array input gracefully' do
      expect { helper.convert_expr_to_liquid_in_fields_json('not an array') }.not_to raise_error
    end
  end

  describe '#convert_field_expr_to_liquid' do
    context 'when field_options is nil' do
      it 'returns early' do
        field_hash = { 'name' => 'test' }
        expect { helper.convert_field_expr_to_liquid(field_hash) }.not_to raise_error
      end
    end

    context 'when field_options is not a Hash' do
      it 'returns early' do
        field_hash = { 'field_options' => 'not a hash' }
        expect { helper.convert_field_expr_to_liquid(field_hash) }.not_to raise_error
      end
    end

    context 'when expr key does not exist' do
      it 'returns without conversion' do
        field_hash = {
          'field_options' => {
            'formula' => 'true'
          }
        }
        helper.convert_field_expr_to_liquid(field_hash)
        expect(field_hash['field_options']).not_to have_key('expr')
      end
    end

    context 'when expr is not a String' do
      it 'returns without conversion' do
        field_hash = {
          'field_options' => {
            'expr' => 123
          }
        }
        helper.convert_field_expr_to_liquid(field_hash)
        expect(field_hash['field_options']['expr']).to eq(123)
      end
    end

    context 'when expr does not contain #{}' do
      it 'returns without conversion' do
        field_hash = {
          'field_options' => {
            'expr' => 'already {{liquid}}'
          }
        }
        helper.convert_field_expr_to_liquid(field_hash)
        expect(field_hash['field_options']['expr']).to eq('already {{liquid}}')
      end
    end

    context 'when expr needs conversion' do
      it 'converts expr from evalserv to liquid format with string key' do
        field_hash = {
          'field_options' => {
            'expr' => 'concat(#{name}, #{cost})'
          }
        }
        helper.convert_field_expr_to_liquid(field_hash)
        expect(field_hash['field_options']['expr']).to eq('concat({{name}}, {{cost}})')
      end

      it 'converts expr from evalserv to liquid format with symbol key' do
        field_hash = {
          field_options: {
            expr: '#{delivery_time} * #{cost}'
          }
        }
        helper.convert_field_expr_to_liquid(field_hash)
        expect(field_hash[:field_options][:expr]).to eq('{{delivery_time}} * {{cost}}')
      end
    end
  end

  describe '#convert_field_expr_to_evalserv' do
    context 'when field_opts is nil or empty' do
      let(:field_hash) { {} }

      it 'returns early if field_opts is nil' do
        expect(helper.convert_field_expr_to_evalserv(field_hash)).to be_nil
      end
    end

    context 'when expr_key is "expr"' do
      let(:field_hash) { { 'field_options' => { 'expr' => 'concat({{name}}, {{cost}})' } } }

      it 'converts the expression from liquid to evalserv format' do
        helper.convert_field_expr_to_evalserv(field_hash)
        expect(field_hash['field_options']['expr']).to eq('concat(#{name}, #{cost})')
      end
    end

    context 'when expr_key is :expr' do
      let(:field_hash) { { 'field_options' => { expr: 'concat({{name}}, {{cost}})' } } }

      it 'converts the expression from liquid to evalserv format' do
        helper.convert_field_expr_to_evalserv(field_hash)
        expect(field_hash['field_options'][:expr]).to eq('concat(#{name}, #{cost})')
      end
    end

    context 'when expr_key is missing' do
      let(:field_hash) { { 'field_options' => { 'other_key' => 'value' } } }

      it 'does nothing when expr_key is not present' do
        helper.convert_field_expr_to_evalserv(field_hash)
        expect(field_hash['field_options']).to eq({ 'other_key' => 'value' })
      end
    end
  end

  describe '#extract_field_options' do
    it 'extracts field_options with string key' do
      field_hash = { 'field_options' => { 'test' => 'value' } }
      result = helper.extract_field_options(field_hash)
      expect(result).to eq({ 'test' => 'value' })
    end

    it 'extracts field_options with symbol key' do
      field_hash = { field_options: { test: 'value' } }
      result = helper.extract_field_options(field_hash)
      expect(result).to eq({ test: 'value' })
    end

    it 'returns nil when field_options is not a Hash' do
      field_hash = { 'field_options' => 'not a hash' }
      result = helper.extract_field_options(field_hash)
      expect(result).to be_nil
    end

    it 'returns nil when field_options is missing' do
      field_hash = { 'name' => 'test' }
      result = helper.extract_field_options(field_hash)
      expect(result).to be_nil
    end

    it 'returns nil when input is not a hash' do
      result = helper.extract_field_options('not a hash')
      expect(result).to be_nil
    end
  end

  describe '#should_convert_expr?' do
    it 'returns true when all conditions are met' do
      field_opts = { 'expr' => '#{field}' }
      result = helper.should_convert_expr?(field_opts, 'expr')
      expect(result).to be true
    end

    it 'returns falsy when expr_key is nil' do
      field_opts = { 'expr' => '#{field}' }
      result = helper.should_convert_expr?(field_opts, nil)
      expect(result).to be_falsy
    end

    it 'returns falsy when expr is not a String' do
      field_opts = { 'expr' => 123 }
      result = helper.should_convert_expr?(field_opts, 'expr')
      expect(result).to be_falsy
    end

    it 'returns falsy when expr does not include #{}' do
      field_opts = { 'expr' => '{{already_liquid}}' }
      result = helper.should_convert_expr?(field_opts, 'expr')
      expect(result).to be_falsy
    end
  end

  describe '#process_nested_fields_expr_conversion' do
    context 'when nested_fields is blank' do
      it 'returns early when fields key is missing' do
        field_hash = { 'field_options' => {} }
        expect { helper.process_nested_fields_expr_conversion(field_hash) }.not_to raise_error
      end

      it 'returns early when fields is nil' do
        field_hash = { 'fields' => nil }
        expect { helper.process_nested_fields_expr_conversion(field_hash) }.not_to raise_error
      end

      it 'returns early when fields is empty array' do
        field_hash = { 'fields' => [] }
        expect { helper.process_nested_fields_expr_conversion(field_hash) }.not_to raise_error
      end
    end

    context 'when nested_fields exist' do
      it 'converts nested fields expressions' do
        field_hash = {
          'fields' => [
            { 'field_options' => { 'expr' => '#{nested_field}' } }
          ]
        }
        helper.process_nested_fields_expr_conversion(field_hash)
        expect(field_hash['fields'][0]['field_options']['expr']).to eq('{{nested_field}}')
      end

      it 'converts section fields expressions' do
        field_hash = {
          'fields' => [
            { 'field_options' => {} }
          ],
          'sections' => [
            {
              'name' => 'Section Choice 1',
              'fields' => [
                { 'field_options' => { 'formula' => 'true', 'expr' => '#{section_field}' } }
              ]
            }
          ]
        }
        helper.process_nested_fields_expr_conversion(field_hash)
        expect(field_hash['sections'][0]['fields'][0]['field_options']['expr']).to eq('{{section_field}}')
      end

      it 'converts both nested and section fields' do
        field_hash = {
          'fields' => [
            { 'field_options' => { 'formula' => 'true', 'expr' => '#{nested}' } }
          ],
          'sections' => [
            {
              'name' => 'Section Choice 1',
              'fields' => [
                { 'field_options' => { 'formula' => 'true', 'expr' => '#{section}' } }
              ]
            }
          ]
        }
        helper.process_nested_fields_expr_conversion(field_hash)
        expect(field_hash['fields'][0]['field_options']['expr']).to eq('{{nested}}')
        expect(field_hash['sections'][0]['fields'][0]['field_options']['expr']).to eq('{{section}}')
      end

      it 'handles section with empty fields array (line 84 - present? check)' do
        field_hash = {
          'sections' => [
            {
              'name' => 'Empty Section',
              'fields' => []  # Empty array - present? returns false
            }
          ]
        }

        # Should not raise error, just skip processing
        expect { helper.process_nested_fields_expr_conversion(field_hash) }.not_to raise_error
      end

      it 'handles section with nil fields (line 84 - present? check)' do
        field_hash = {
          'sections' => [
            {
              'name' => 'Section Without Fields',
              'fields' => nil  # nil - present? returns false
            }
          ]
        }

        # Should not raise error, just skip processing
        expect { helper.process_nested_fields_expr_conversion(field_hash) }.not_to raise_error
      end

      it 'converts expressions only in sections with present fields (line 84)' do
        field_hash = {
          'sections' => [
            {
              'name' => 'Section 1',
              'fields' => [
                { 'field_options' => { 'formula' => 'true', 'expr' => '#{field1}' } }
              ]
            },
            {
              'name' => 'Section 2 - Empty',
              'fields' => []  # This should be skipped due to present? check
            },
            {
              'name' => 'Section 3',
              'fields' => [
                { 'field_options' => { 'formula' => 'true', 'expr' => '#{field3}' } }
              ]
            }
          ]
        }

        helper.process_nested_fields_expr_conversion(field_hash)

        expect(field_hash['sections'][0]['fields'][0]['field_options']['expr']).to eq('{{field1}}')
        expect(field_hash['sections'][1]['fields']).to eq([])  # Unchanged
        expect(field_hash['sections'][2]['fields'][0]['field_options']['expr']).to eq('{{field3}}')
      end
    end
  end
end

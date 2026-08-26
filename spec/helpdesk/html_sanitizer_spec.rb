# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Helpdesk::HtmlSanitizer, type: :unit do
  describe '.sanitize_hash' do
    context 'with a simple hash' do
      it 'sanitizes string values' do
        input = { name: '<b>John</b>', description: '<p>A user</p>' }
        expected = { name: 'John', description: ' A user ' }
        expect(described_class.sanitize_hash(input)).to eq(expected)
      end
    end

    context 'with a nested hash' do
      it 'recursively sanitizes string values' do
        input = { user: { first_name: '<i>Jane</i>', last_name: '<script>Doe</script>' } }
        expected = { user: { first_name: 'Jane', last_name: '' } }
        expect(described_class.sanitize_hash(input)).to eq(expected)
      end
    end

    context 'with an array of strings' do
      it 'sanitizes each string in the array' do
        input = { tags: ['<p>urgent</p>', '<b>critical</b>'] }
        expected = { tags: [' urgent ', 'critical'] }
        expect(described_class.sanitize_hash(input)).to eq(expected)
      end
    end

    context 'with an array of hashes' do
      it 'recursively sanitizes values in each hash within the array' do
        input = { items: [{ name: '<b>Item 1</b>' }, { name: '<i>Item 2</i>' }] }
        expected = { items: [{ name: 'Item 1' }, { name: 'Item 2' }] }
        expect(described_class.sanitize_hash(input)).to eq(expected)
      end
    end

    context 'with mixed data types' do
      it 'only sanitizes string values and leaves other types unchanged' do
        input = {
          name: '<a>Test</a>',
          count: 10,
          is_active: true,
          extra_info: nil,
          ids: [1, 2, 3]
        }
        expected = {
          name: 'Test',
          count: 10,
          is_active: true,
          extra_info: nil,
          ids: [1, 2, 3]
        }
        expect(described_class.sanitize_hash(input)).to eq(expected)
      end
    end

    context 'with a complex nested structure' do
      it 'handles deeply nested hashes and arrays correctly' do
        input = {
          level1: {
            html: '<a>L1</a>',
            level2: [
              { num: 1, text: '<b>L2.1</b>' },
              { level3: { deep_html: '<script>danger</script>deep' } }
            ]
          }
        }
        expected = {
          level1: {
            html: 'L1',
            level2: [
              { num: 1, text: 'L2.1' },
              { level3: { deep_html: 'deep' } }
            ]
          }
        }
        expect(described_class.sanitize_hash(input)).to eq(expected)
      end
    end

    context 'with an empty hash' do
      it 'returns an empty hash' do
        expect(described_class.sanitize_hash({})).to eq({})
      end
    end

    context 'with a hash containing an empty array' do
      it 'returns the hash with the empty array' do
        input = { items: [] }
        expect(described_class.sanitize_hash(input)).to eq(input)
      end
    end
  end
end

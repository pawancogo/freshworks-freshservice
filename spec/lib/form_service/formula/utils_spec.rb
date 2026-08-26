# frozen_string_literal: true

require 'spec_helper'

describe FormService::Formula::Utils, type: :unit do
  let(:test_class) do
    Class.new do
      include FormService::Formula::Utils
      attr_accessor :item
    end
  end

  describe '#field_name_by_id' do
    it 'builds field_name_by_id from item.flat_fields when item is present' do
      test_instance = test_class.new
      mock_field1 = double('field', id: 1, name: 'cf_field1')
      mock_field2 = double('field', id: 2, name: 'cf_field2')
      mock_item = double('item', flat_fields: [mock_field1, mock_field2])

      test_instance.item = mock_item

      result = test_instance.send(:field_name_by_id)

      expect(result).to eq({
                             '1' => 'cf_field1',
                             '2' => 'cf_field2'
                           })
    end

    it 'returns empty hash when item is blank' do
      test_instance = test_class.new
      test_instance.item = nil

      result = test_instance.send(:field_name_by_id)

      expect(result).to eq({})
    end

    it 'caches the result' do
      test_instance = test_class.new
      mock_field = double('field', id: 1, name: 'field1')
      mock_item = double('item', flat_fields: [mock_field])

      test_instance.item = mock_item

      # First call
      result1 = test_instance.send(:field_name_by_id)
      # Second call should use cached value
      result2 = test_instance.send(:field_name_by_id)

      expect(result1).to eq(result2)
      expect(result1).to eq({ '1' => 'field1' })
      expect(mock_item).to have_received(:flat_fields).once
    end

    # Covers utils.rb:117 - edge case when flat_fields is empty
    it 'returns empty hash when item has flat_fields but they are empty' do
      test_instance = test_class.new
      mock_item = double('item', flat_fields: [])

      test_instance.item = mock_item

      result = test_instance.send(:field_name_by_id)
      expect(result).to eq({})
    end

    it 'handles the @item.present? check on line 117' do
      test_instance = test_class.new
      mock_field = double('field', id: 1, name: 'cf_field1')
      mock_item = double('item', flat_fields: [mock_field])

      test_instance.item = mock_item

      # This ensures line 117 (@item.present? check) is executed
      result = test_instance.send(:field_name_by_id)
      expect(result).to eq({ '1' => 'cf_field1' })
    end

    it 'executes the false branch of the ternary when item is not present but not blank' do
      test_instance = test_class.new

      # present? => false, blank? => false
      fake_item = double('item', present?: false, blank?: false, flat_fields: [])
      test_instance.item = fake_item

      result = test_instance.send(:field_name_by_id)

      expect(result).to eq({})
    end
  end
end

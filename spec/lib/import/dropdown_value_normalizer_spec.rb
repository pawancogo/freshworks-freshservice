# frozen_string_literal: true

require 'rails_helper'

class DropdownValueNormalizerTestClass
  include Import::DropdownValueNormalizer
end

RSpec.describe Import::DropdownValueNormalizer, type: :unit do
  let(:normalizer) { DropdownValueNormalizerTestClass.new }

  describe '#decode_html_entities' do
    it 'decodes ampersand entity' do
      expect(normalizer.decode_html_entities('A&amp;B')).to eq('A&B')
    end

    it 'decodes less than entity' do
      expect(normalizer.decode_html_entities('&lt;Test')).to eq('<Test')
    end

    it 'decodes greater than entity' do
      expect(normalizer.decode_html_entities('Test&gt;')).to eq('Test>')
    end

    it 'decodes double quote entity' do
      expect(normalizer.decode_html_entities('&quot;quoted&quot;')).to eq('"quoted"')
    end

    it 'decodes numeric apostrophe entity' do
      expect(normalizer.decode_html_entities('it&#39;s')).to eq("it's")
    end

    it 'decodes multiple entities in one string' do
      expect(normalizer.decode_html_entities('&lt;A&amp;B&gt;')).to eq('<A&B>')
    end

    it 'returns plain string unchanged' do
      expect(normalizer.decode_html_entities('plain text')).to eq('plain text')
    end

    it 'returns nil for nil input' do
      expect(normalizer.decode_html_entities(nil)).to be_nil
    end

    it 'returns non-string input unchanged' do
      expect(normalizer.decode_html_entities(123)).to eq(123)
    end
  end

  describe '#dropdown_choice_matches?' do
    let(:choices_with_encoded_values) do
      [
        { 'value' => 'A&amp;B', 'id' => 1 },
        { 'value' => '&lt;Test&gt;', 'id' => 2 },
        { 'value' => 'Plain Option', 'id' => 3 },
        { 'value' => '&quot;Contract&quot;', 'id' => 4 }
      ]
    end

    it 'matches plain value with encoded choice using decoded comparison' do
      expect(normalizer.dropdown_choice_matches?(choices_with_encoded_values, 'A&B')).to be true
    end

    it 'matches encoded value with encoded choice directly' do
      expect(normalizer.dropdown_choice_matches?(choices_with_encoded_values, 'A&amp;B')).to be true
    end

    it 'matches plain value with angle brackets' do
      expect(normalizer.dropdown_choice_matches?(choices_with_encoded_values, '<Test>')).to be true
    end

    it 'matches plain text options directly' do
      expect(normalizer.dropdown_choice_matches?(choices_with_encoded_values, 'Plain Option')).to be true
    end

    it 'matches quoted values' do
      expect(normalizer.dropdown_choice_matches?(choices_with_encoded_values, '"Contract"')).to be true
    end

    it 'returns false for non-existent value' do
      expect(normalizer.dropdown_choice_matches?(choices_with_encoded_values, 'NonExistent')).to be false
    end

    it 'returns false for blank value' do
      expect(normalizer.dropdown_choice_matches?(choices_with_encoded_values, '')).to be false
      expect(normalizer.dropdown_choice_matches?(choices_with_encoded_values, nil)).to be false
    end

    it 'returns false for blank choices' do
      expect(normalizer.dropdown_choice_matches?([], 'A&B')).to be false
      expect(normalizer.dropdown_choice_matches?(nil, 'A&B')).to be false
    end
  end

  describe '#find_matching_choice' do
    let(:choices) do
      [
        { 'value' => 'A&amp;B', 'id' => 1 },
        { 'value' => 'Plain Option', 'id' => 2 }
      ]
    end

    it 'returns the matching choice hash when matched with plain value' do
      result = normalizer.find_matching_choice(choices, 'A&B')
      expect(result).to eq({ 'value' => 'A&amp;B', 'id' => 1 })
    end

    it 'returns the matching choice hash for encoded value' do
      result = normalizer.find_matching_choice(choices, 'A&amp;B')
      expect(result).to eq({ 'value' => 'A&amp;B', 'id' => 1 })
    end

    it 'returns the matching choice hash for plain text match' do
      result = normalizer.find_matching_choice(choices, 'Plain Option')
      expect(result).to eq({ 'value' => 'Plain Option', 'id' => 2 })
    end

    it 'returns nil for non-existent value' do
      expect(normalizer.find_matching_choice(choices, 'NonExistent')).to be_nil
    end

    it 'returns nil for blank inputs' do
      expect(normalizer.find_matching_choice(choices, nil)).to be_nil
      expect(normalizer.find_matching_choice(nil, 'A&B')).to be_nil
    end
  end

  describe '#dropdown_value_included?' do
    let(:choice_values) { ['A&amp;B', '&lt;Test&gt;', 'Plain Option'] }

    it 'matches plain value with encoded choice value' do
      expect(normalizer.dropdown_value_included?(choice_values, 'A&B')).to be true
    end

    it 'matches encoded value directly' do
      expect(normalizer.dropdown_value_included?(choice_values, 'A&amp;B')).to be true
    end

    it 'matches plain text directly' do
      expect(normalizer.dropdown_value_included?(choice_values, 'Plain Option')).to be true
    end

    it 'returns false for non-existent value' do
      expect(normalizer.dropdown_value_included?(choice_values, 'NonExistent')).to be false
    end

    it 'returns false for blank inputs' do
      expect(normalizer.dropdown_value_included?(choice_values, nil)).to be false
      expect(normalizer.dropdown_value_included?(nil, 'A&B')).to be false
    end
  end

  describe '#build_normalized_choices_hash' do
    let(:choices) do
      [
        { 'value' => 'A&amp;B', 'id' => 1 },
        { 'value' => 'Plain Option', 'id' => 2 }
      ]
    end

    it 'maps both encoded and decoded values to the same ID' do
      hash = normalizer.build_normalized_choices_hash(choices)
      expect(hash['A&amp;B']).to eq(1)
      expect(hash['A&B']).to eq(1)
    end

    it 'maps plain values correctly' do
      hash = normalizer.build_normalized_choices_hash(choices)
      expect(hash['Plain Option']).to eq(2)
    end

    it 'returns empty hash for blank choices' do
      expect(normalizer.build_normalized_choices_hash([])).to eq({})
      expect(normalizer.build_normalized_choices_hash(nil)).to eq({})
    end
  end

  describe '#find_normalized_hash_key' do
    let(:hash) { { 'A&amp;B' => 'value1', 'Plain Key' => 'value2' } }

    it 'finds key using direct lookup when exact match exists' do
      expect(normalizer.find_normalized_hash_key(hash, 'A&amp;B')).to eq('A&amp;B')
    end

    it 'finds encoded key using plain value through normalization' do
      expect(normalizer.find_normalized_hash_key(hash, 'A&B')).to eq('A&amp;B')
    end

    it 'finds plain key directly' do
      expect(normalizer.find_normalized_hash_key(hash, 'Plain Key')).to eq('Plain Key')
    end

    it 'returns nil for non-existent key' do
      expect(normalizer.find_normalized_hash_key(hash, 'NonExistent')).to be_nil
    end

    it 'returns nil for blank inputs' do
      expect(normalizer.find_normalized_hash_key(hash, nil)).to be_nil
      expect(normalizer.find_normalized_hash_key(nil, 'A&B')).to be_nil
    end
  end

  describe '#normalized_hash_fetch' do
    let(:hash) { { 'A&amp;B' => { nested: 'data' }, 'Plain Key' => 'value2' } }

    it 'fetches value using direct key match' do
      expect(normalizer.normalized_hash_fetch(hash, 'A&amp;B')).to eq({ nested: 'data' })
    end

    it 'fetches value using normalized key lookup' do
      expect(normalizer.normalized_hash_fetch(hash, 'A&B')).to eq({ nested: 'data' })
    end

    it 'returns nil for non-existent key' do
      expect(normalizer.normalized_hash_fetch(hash, 'NonExistent')).to be_nil
    end

    it 'returns nil for blank inputs' do
      expect(normalizer.normalized_hash_fetch(hash, nil)).to be_nil
      expect(normalizer.normalized_hash_fetch(nil, 'A&B')).to be_nil
    end
  end

  describe '#section_choice_matches?' do
    let(:section_choices) { ['A&amp;B', '&lt;Full-Time&gt;', 'Plain Choice'] }

    it 'matches plain value with encoded section choice' do
      expect(normalizer.section_choice_matches?(section_choices, 'A&B')).to be true
    end

    it 'matches angle bracket values' do
      expect(normalizer.section_choice_matches?(section_choices, '<Full-Time>')).to be true
    end

    it 'matches plain choices directly' do
      expect(normalizer.section_choice_matches?(section_choices, 'Plain Choice')).to be true
    end

    it 'returns false for non-existent value' do
      expect(normalizer.section_choice_matches?(section_choices, 'NonExistent')).to be false
    end

    it 'returns false for blank inputs' do
      expect(normalizer.section_choice_matches?(section_choices, nil)).to be false
      expect(normalizer.section_choice_matches?(nil, 'A&B')).to be false
    end
  end

  describe 'integration: CSV import dropdown validation scenario' do
    context 'when dropdown choices contain special characters' do
      let(:field_choices) do
        [
          { 'value' => 'A&amp;B', 'id' => 1 },
          { 'value' => '&lt;Test&gt;', 'id' => 2 },
          { 'value' => '&quot;Contract&quot;', 'id' => 3 },
          { 'value' => 'Regular Option', 'id' => 4 }
        ]
      end

      it 'validates CSV value "A&B" against stored "A&amp;B"' do
        csv_value = 'A&B'
        expect(normalizer.dropdown_choice_matches?(field_choices, csv_value)).to be true
      end

      it 'validates CSV value "<Test>" against stored "&lt;Test&gt;"' do
        csv_value = '<Test>'
        expect(normalizer.dropdown_choice_matches?(field_choices, csv_value)).to be true
      end

      it 'validates CSV value "\"Contract\"" against stored "&quot;Contract&quot;"' do
        csv_value = '"Contract"'
        expect(normalizer.dropdown_choice_matches?(field_choices, csv_value)).to be true
      end

      it 'validates plain CSV values directly' do
        csv_value = 'Regular Option'
        expect(normalizer.dropdown_choice_matches?(field_choices, csv_value)).to be true
      end

      it 'rejects invalid CSV values' do
        csv_value = 'Invalid Option'
        expect(normalizer.dropdown_choice_matches?(field_choices, csv_value)).to be false
      end
    end

    context 'when multiselect dropdown contains special characters' do
      let(:field_choices) do
        [
          { 'value' => 'A&amp;B', 'id' => 1 },
          { 'value' => 'Option 2', 'id' => 2 },
          { 'value' => '&lt;Special&gt;', 'id' => 3 }
        ]
      end

      it 'builds lookup hash that works with plain CSV values' do
        choices_hash = normalizer.build_normalized_choices_hash(field_choices)

        # CSV multiselect value parsing
        csv_value = 'A&B, Option 2, <Special>'
        field_values = csv_value.split(',').map(&:strip)

        ms_value = field_values.map { |val| choices_hash[val] || -1 }

        expect(ms_value).to eq([1, 2, 3])
        expect(ms_value).not_to include(-1)
      end
    end

    context 'when nested/dependent dropdown choices contain special characters' do
      # Simulates the nested_choices structure used in validate_dropdowns
      let(:dependent_choices) do
        {
          'A&amp;B' => {
            'Level1&amp;Choice' => ['Level2&amp;Option1', 'Level2&amp;Option2'],
            'Level1 Plain' => ['Level2 Plain']
          },
          'Plain Parent' => {
            'Plain L1' => ['Plain L2']
          }
        }
      end

      it 'fetches level 0 choices with plain value against encoded key' do
        # CSV value is plain, stored key is encoded
        result = normalizer.normalized_hash_fetch(dependent_choices, 'A&B')
        expect(result).to be_a(Hash)
        expect(result.keys).to include('Level1&amp;Choice')
      end

      it 'fetches level 0 choices with encoded value against encoded key' do
        result = normalizer.normalized_hash_fetch(dependent_choices, 'A&amp;B')
        expect(result).to be_a(Hash)
        expect(result.keys).to include('Level1&amp;Choice')
      end

      it 'fetches level 1 choices with plain value against encoded key' do
        level0 = normalizer.normalized_hash_fetch(dependent_choices, 'A&B')
        result = normalizer.normalized_hash_fetch(level0, 'Level1&Choice')
        expect(result).to eq(['Level2&amp;Option1', 'Level2&amp;Option2'])
      end

      it 'validates level 1 value inclusion with HTML-encoded choices' do
        level0 = normalizer.normalized_hash_fetch(dependent_choices, 'A&B')
        level0_keys = level0&.keys || []

        # Plain CSV value should match encoded stored key
        expect(normalizer.dropdown_value_included?(level0_keys, 'Level1&Choice')).to be true
        expect(normalizer.dropdown_value_included?(level0_keys, 'Level1 Plain')).to be true
        expect(normalizer.dropdown_value_included?(level0_keys, 'Invalid')).to be false
      end

      it 'validates level 2 value inclusion with HTML-encoded choices' do
        level0 = normalizer.normalized_hash_fetch(dependent_choices, 'A&B')
        level1 = normalizer.normalized_hash_fetch(level0, 'Level1&Choice')

        # Plain CSV value should match encoded stored value
        expect(normalizer.dropdown_value_included?(level1, 'Level2&Option1')).to be true
        expect(normalizer.dropdown_value_included?(level1, 'Level2&Option2')).to be true
        expect(normalizer.dropdown_value_included?(level1, 'Invalid')).to be false
      end

      it 'handles nil level 0 choices gracefully' do
        result = normalizer.normalized_hash_fetch(dependent_choices, 'NonExistent')
        expect(result).to be_nil

        # Simulating level_0_choices&.keys || [] pattern
        keys = result&.keys || []
        expect(normalizer.dropdown_value_included?(keys, 'anything')).to be false
      end

      it 'handles nil level 1 choices gracefully' do
        level0 = normalizer.normalized_hash_fetch(dependent_choices, 'A&B')
        result = normalizer.normalized_hash_fetch(level0, 'NonExistent')
        expect(result).to be_nil

        # Simulating level_1_choices || [] pattern
        choices = result || []
        expect(normalizer.dropdown_value_included?(choices, 'anything')).to be false
      end
    end

    context 'when prefill scenario with HTML-encoded field choices' do
      let(:field_choices) { ['A&amp;B', 'Option&lt;2&gt;', 'Plain Choice'] }

      it 'validates prefill value against HTML-encoded choices' do
        # Prefill value should match when normalized
        expect(normalizer.dropdown_value_included?(field_choices, 'A&B')).to be true
        expect(normalizer.dropdown_value_included?(field_choices, 'Option<2>')).to be true
        expect(normalizer.dropdown_value_included?(field_choices, 'Plain Choice')).to be true
      end

      it 'returns false for invalid prefill value' do
        expect(normalizer.dropdown_value_included?(field_choices, 'Invalid')).to be false
      end

      it 'handles blank field choices in prefill' do
        expect(normalizer.dropdown_value_included?([], 'A&B')).to be false
        expect(normalizer.dropdown_value_included?(nil, 'A&B')).to be false
      end

      it 'handles blank value in prefill' do
        expect(normalizer.dropdown_value_included?(field_choices, nil)).to be false
        expect(normalizer.dropdown_value_included?(field_choices, '')).to be false
      end
    end

    context 'edge cases for dependent dropdown validation' do
      let(:nested_hash) do
        {
          'Parent&amp;Value' => {
            'Child&amp;Value' => ['Grandchild&amp;1', 'Grandchild&amp;2']
          }
        }
      end

      it 'correctly chains normalized lookups through multiple levels' do
        # Level 0: lookup parent
        level0 = normalizer.normalized_hash_fetch(nested_hash, 'Parent&Value')
        expect(level0).not_to be_nil

        # Level 1: lookup child within parent
        level1 = normalizer.normalized_hash_fetch(level0, 'Child&Value')
        expect(level1).to eq(['Grandchild&amp;1', 'Grandchild&amp;2'])

        # Level 2: validate grandchild inclusion
        expect(normalizer.dropdown_value_included?(level1, 'Grandchild&1')).to be true
        expect(normalizer.dropdown_value_included?(level1, 'Grandchild&2')).to be true
      end

      it 'handles mixed encoded and plain values in same hash' do
        mixed_hash = {
          'Encoded&amp;Key' => 'value1',
          'Plain Key' => 'value2'
        }

        expect(normalizer.normalized_hash_fetch(mixed_hash, 'Encoded&Key')).to eq('value1')
        expect(normalizer.normalized_hash_fetch(mixed_hash, 'Plain Key')).to eq('value2')
      end

      it 'handles empty nested structures' do
        empty_nested = { 'Key' => {} }
        level0 = normalizer.normalized_hash_fetch(empty_nested, 'Key')
        expect(level0).to eq({})

        # Empty hash keys
        keys = level0&.keys || []
        expect(normalizer.dropdown_value_included?(keys, 'anything')).to be false
      end
    end
  end
end

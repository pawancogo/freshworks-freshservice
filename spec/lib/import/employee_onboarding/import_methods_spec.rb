# frozen_string_literal: true

require 'rails_helper'

# Test class that includes the ImportMethods module for isolated testing
class ImportMethodsTestClass
  include Import::EmployeeOnboarding::ImportMethods

  attr_accessor :failed_items, :form_field_values, :item_fields, :l1_val, :l2_val, :ms_value

  def initialize
    @failed_items = {}
    @form_field_values = {}
    @item_fields = {}
    @l1_val = nil
    @l2_val = nil
    @ms_value = []
  end

  # Stub methods that are dependencies from other modules
  def current_account
    Account.current
  end

  def set_failed_item(field, error_val, item_name = '', options = {})
    label = field.is_a?(String) ? field : (field['label'] || field[:label])
    @failed_items[label] = I18n.t(error_val, **options) if @failed_items[label].blank?
  end

  def escape_input_value(val)
    CGI.escapeHTML(val) rescue val
  end
end

RSpec.describe Import::EmployeeOnboarding::ImportMethods, type: :unit do
  let(:import_methods) { ImportMethodsTestClass.new }

  describe '#get_nested_field_val' do
    let(:field) { { 'name' => 'test_field', 'label' => 'Test Field' } }

    context 'when prefill is true with HTML-encoded field choices' do
      let(:field_choices) { ['A&amp;B', 'Option&lt;2&gt;', 'Plain Choice'] }
      let(:prefill_field_hash) do
        {
          nested_rules: [
            { name: 'test_field', value: 'A&B' }
          ]
        }
      end

      it 'validates prefill value against HTML-encoded choices using normalized comparison (line 330)' do
        result = import_methods.get_nested_field_val(nil, field, field_choices, true, prefill_field_hash)
        # 'A&B' should match 'A&amp;B' after normalization
        expect(result).to eq('A&B')
      end

      it 'returns nil when prefill value does not match any HTML-encoded choice (line 330)' do
        invalid_prefill = {
          nested_rules: [
            { name: 'test_field', value: 'Invalid Value' }
          ]
        }
        result = import_methods.get_nested_field_val(nil, field, field_choices, true, invalid_prefill)
        expect(result).to be_nil
      end

      it 'handles HTML-encoded prefill value against HTML-encoded choices (line 330)' do
        encoded_prefill = {
          nested_rules: [
            { name: 'test_field', value: 'A&amp;B' }
          ]
        }
        result = import_methods.get_nested_field_val(nil, field, field_choices, true, encoded_prefill)
        expect(result).to eq('A&amp;B')
      end

      it 'handles empty field choices (line 330)' do
        result = import_methods.get_nested_field_val(nil, field, [], true, prefill_field_hash)
        expect(result).to be_nil
      end

      it 'handles nil field choices (line 330)' do
        result = import_methods.get_nested_field_val(nil, field, nil, true, prefill_field_hash)
        expect(result).to be_nil
      end

      it 'validates plain text choice in prefill (line 330)' do
        plain_prefill = {
          nested_rules: [
            { name: 'test_field', value: 'Plain Choice' }
          ]
        }
        result = import_methods.get_nested_field_val(nil, field, field_choices, true, plain_prefill)
        expect(result).to eq('Plain Choice')
      end

      it 'validates angle bracket values in prefill (line 330)' do
        angle_prefill = {
          nested_rules: [
            { name: 'test_field', value: 'Option<2>' }
          ]
        }
        result = import_methods.get_nested_field_val(nil, field, field_choices, true, angle_prefill)
        expect(result).to eq('Option<2>')
      end
    end

    context 'when prefill is false' do
      it 'fetches value from item_fields when item_id is present' do
        import_methods.item_fields = { '123.test_field': 'Test Value' }
        result = import_methods.get_nested_field_val('123', field, [], false, {})
        expect(result).to eq('Test Value')
      end

      it 'fetches and escapes value from form_field_values when item_id is nil' do
        import_methods.form_field_values = { test_field: 'A&B' }
        result = import_methods.get_nested_field_val(nil, field, [], false, {})
        expect(result).to eq('A&amp;B')
      end
    end

    context 'when prefill_field_hash is empty' do
      it 'returns nil when prefill_field_hash is empty' do
        result = import_methods.get_nested_field_val(nil, field, ['Choice1'], true, {})
        expect(result).to be_nil
      end
    end
  end

  describe '#validate_dropdowns with simple dropdown' do
    let(:simple_field) do
      {
        'name' => 'simple_dropdown',
        'label' => 'Simple Dropdown',
        'required' => false,
        'field_options' => {},
        'choices' => [
          { 'id' => 1, 'value' => 'A&amp;B' },
          { 'id' => 2, 'value' => '&lt;Test&gt;' },
          { 'id' => 3, 'value' => 'Plain Option' },
          { 'id' => 4, 'value' => '&quot;Quoted&quot;' }
        ]
      }
    end

    it 'validates plain CSV value against HTML-encoded choice (line 340)' do
      result = import_methods.validate_dropdowns(simple_field, 'A&B', nil, false, {}, '')
      expect(result).to eq('A&B')
      expect(import_methods.failed_items).to be_empty
    end

    it 'validates angle bracket values (line 340)' do
      result = import_methods.validate_dropdowns(simple_field, '<Test>', nil, false, {}, '')
      expect(result).to eq('<Test>')
      expect(import_methods.failed_items).to be_empty
    end

    it 'validates quoted values (line 340)' do
      result = import_methods.validate_dropdowns(simple_field, '"Quoted"', nil, false, {}, '')
      expect(result).to eq('"Quoted"')
      expect(import_methods.failed_items).to be_empty
    end

    it 'validates plain text option directly (line 340)' do
      result = import_methods.validate_dropdowns(simple_field, 'Plain Option', nil, false, {}, '')
      expect(result).to eq('Plain Option')
      expect(import_methods.failed_items).to be_empty
    end

    it 'validates HTML-encoded input against HTML-encoded choice (line 340)' do
      result = import_methods.validate_dropdowns(simple_field, 'A&amp;B', nil, false, {}, '')
      expect(result).to eq('A&amp;B')
      expect(import_methods.failed_items).to be_empty
    end

    it 'sets failed item for invalid value (line 343)' do
      import_methods.validate_dropdowns(simple_field, 'Invalid', nil, false, {}, '')
      expect(import_methods.failed_items['Simple Dropdown']).to be_present
    end

    it 'sets failed item for empty required field in prefill mode (line 342)' do
      simple_field['required'] = true
      import_methods.validate_dropdowns(simple_field, 'Invalid', nil, true, {}, '')
      expect(import_methods.failed_items['Simple Dropdown']).to be_present
    end

    it 'handles blank value' do
      result = import_methods.validate_dropdowns(simple_field, '', nil, false, {}, '')
      expect(result).to eq('')
      expect(import_methods.failed_items).to be_empty
    end

    it 'handles nil value' do
      result = import_methods.validate_dropdowns(simple_field, nil, nil, false, {}, '')
      expect(result).to be_nil
      expect(import_methods.failed_items).to be_empty
    end
  end

  describe '#validate_dropdowns with dependent fields (mocked nested_choices)' do
    let(:level2_field) do
      {
        'name' => 'level2_field',
        'label' => 'Level 2',
        'required' => false,
        'fields' => []
      }
    end

    let(:level1_field) do
      {
        'name' => 'level1_field',
        'label' => 'Level 1',
        'required' => false,
        'fields' => [level2_field]
      }
    end

    let(:dependent_field) do
      {
        'name' => 'dependent_dropdown',
        'label' => 'Dependent Dropdown',
        'required' => false,
        'field_options' => { 'dependent' => true },
        'fields' => [level1_field],
        'choices' => [
          { 'id' => 'c1', 'value' => 'Parent&amp;Choice' },
          { 'id' => 'c2', 'value' => 'Plain Parent' }
        ]
      }
    end

    before do
      # Mock nested_choices to return a simple structure that avoids the complex setup
      allow(import_methods).to receive(:nested_choices).and_return(
        {
          'Parent&amp;Choice' => {
            'Level1&amp;Choice' => ['Level2&amp;Option1'],
            'Level1 Plain' => ['Level2 Plain']
          },
          'Plain Parent' => {
            'Plain L1' => ['Plain L2']
          }
        }
      )
    end

    context 'when validating with HTML-encoded parent value' do
      before do
        import_methods.form_field_values = {
          level1_field: 'Level1&Choice',
          level2_field: 'Level2&Option1'
        }
      end

      it 'validates level 0 with plain input against HTML-encoded choice (line 340, 351, 352)' do
        result = import_methods.validate_dropdowns(dependent_field, 'Parent&Choice', nil, false, {}, '')
        expect(result).to eq('Parent&Choice')
        expect(import_methods.failed_items).to be_empty
      end

      it 'validates level 1 value with normalized comparison (line 352, 353, 354)' do
        import_methods.validate_dropdowns(dependent_field, 'Parent&Choice', nil, false, {}, '')
        expect(import_methods.l1_val).to eq('Level1&amp;Choice')
      end

      it 'handles required level 1 field with blank value (line 353)' do
        level1_field['required'] = true
        import_methods.form_field_values = { level1_field: '' }

        import_methods.validate_dropdowns(dependent_field, 'Parent&Choice', nil, false, {}, '')
        expect(import_methods.failed_items['Level 1']).to be_present
      end

      it 'sets failed item for invalid level 1 value not in choices (line 354)' do
        import_methods.form_field_values = {
          level1_field: 'Invalid L1 Value'
        }
        import_methods.validate_dropdowns(dependent_field, 'Parent&Choice', nil, false, {}, '')
        expect(import_methods.failed_items['Level 1']).to be_present
      end

      it 'covers line 352 - get_nested_field_val with form_field_values' do
        # Line 352: @l1_val = get_nested_field_val(item_id, level_1_field, level_0_choices&.keys || [], prefill, prefill_field_hash)
        # This test exercises the code path where level_0_choices has keys and get_nested_field_val returns a value
        import_methods.form_field_values = {
          level1_field: 'Level1&Choice'
        }
        import_methods.validate_dropdowns(dependent_field, 'Parent&Choice', nil, false, {}, '')
        # @l1_val should be set to the escaped value from form_field_values
        expect(import_methods.l1_val).to eq('Level1&amp;Choice')
      end

      it 'covers line 354 - invalid level 1 value triggers failed item' do
        # Line 354: set_failed_item(...) and return if !prefill && @l1_val.present? && !dropdown_value_included?(level_0_choices&.keys, @l1_val)
        # This tests when @l1_val is present but doesn't match any choice (after normalization)
        import_methods.form_field_values = {
          level1_field: 'CompletelyInvalidChoice'
        }
        import_methods.validate_dropdowns(dependent_field, 'Parent&Choice', nil, false, {}, '')
        expect(import_methods.failed_items['Level 1']).to be_present
      end

      it 'validates level 2 value with normalized comparison (line 357, 358, 360)' do
        import_methods.validate_dropdowns(dependent_field, 'Parent&Choice', nil, false, {}, '')
        expect(import_methods.l2_val).to eq('Level2&amp;Option1')
      end

      it 'handles required level 2 field with blank value (line 359)' do
        level2_field['required'] = true
        import_methods.form_field_values = {
          level1_field: 'Level1&Choice',
          level2_field: ''
        }
        import_methods.validate_dropdowns(dependent_field, 'Parent&Choice', nil, false, {}, '')
        expect(import_methods.failed_items['Level 2']).to be_present
      end

      it 'sets failed item for invalid level 2 value (line 360)' do
        import_methods.form_field_values = {
          level1_field: 'Level1&Choice',
          level2_field: 'Invalid L2 Value'
        }
        import_methods.validate_dropdowns(dependent_field, 'Parent&Choice', nil, false, {}, '')
        expect(import_methods.failed_items['Level 2']).to be_present
      end
    end

    context 'when level_0_choices is nil (normalized_hash_fetch returns nil)' do
      it 'uses || [] fallback on line 351 and returns with failed item on line 353 when l1_val is present' do
        allow(import_methods).to receive(:nested_choices).and_return({ 'UnmatchedKey' => {} })
        import_methods.form_field_values = { level1_field: 'SomeValue' }

        import_methods.validate_dropdowns(dependent_field, 'Parent&Choice', nil, false, {}, '')
        expect(import_methods.l1_val).to eq('SomeValue')
        expect(import_methods.failed_items['Level 1']).to be_present
      end

      it 'uses || [] fallback on line 351 and skips line 353 when l1_val is blank' do
        allow(import_methods).to receive(:nested_choices).and_return({ 'UnmatchedKey' => {} })
        import_methods.form_field_values = {}

        import_methods.validate_dropdowns(dependent_field, 'Parent&Choice', nil, false, {}, '')
        expect(import_methods.l1_val).to be_nil
        expect(import_methods.failed_items).to be_empty
      end
    end

    context 'when prefill is true' do
      let(:prefill_field_hash) do
        {
          nested_rules: [
            { name: 'level1_field', value: 'Level1&Choice' },
            { name: 'level2_field', value: 'Level2&Option1' }
          ]
        }
      end

      it 'uses prefill values for level 1 validation (line 352)' do
        result = import_methods.validate_dropdowns(dependent_field, 'Parent&Choice', nil, true, prefill_field_hash, '')
        expect(result).to eq('Parent&Choice')
      end
    end
  end

  describe '#validate_multiselect_dropdown with HTML-encoded choices' do
    let(:multiselect_field) do
      {
        'name' => 'multiselect_dropdown',
        'label' => 'Multiselect',
        'required' => false,
        'choices' => [
          { 'id' => 1, 'value' => 'A&amp;B' },
          { 'id' => 2, 'value' => '&lt;Special&gt;' },
          { 'id' => 3, 'value' => 'Plain Option' },
          { 'id' => 4, 'value' => '&quot;Quoted&quot;' }
        ]
      }
    end

    it 'validates multiselect with plain CSV values against HTML-encoded choices' do
      import_methods.validate_multiselect_dropdown(multiselect_field, 'A&B, Plain Option', false, '')
      expect(import_methods.ms_value).to contain_exactly(1, 3)
      expect(import_methods.failed_items).to be_empty
    end

    it 'validates multiselect with angle bracket values' do
      import_methods.validate_multiselect_dropdown(multiselect_field, '<Special>', false, '')
      expect(import_methods.ms_value).to contain_exactly(2)
      expect(import_methods.failed_items).to be_empty
    end

    it 'validates multiselect with quoted values' do
      import_methods.validate_multiselect_dropdown(multiselect_field, '"Quoted"', false, '')
      expect(import_methods.ms_value).to contain_exactly(4)
      expect(import_methods.failed_items).to be_empty
    end

    it 'validates multiselect with all special character types' do
      import_methods.validate_multiselect_dropdown(multiselect_field, 'A&B, <Special>, "Quoted"', false, '')
      expect(import_methods.ms_value).to contain_exactly(1, 2, 4)
      expect(import_methods.failed_items).to be_empty
    end

    it 'validates multiselect with HTML-encoded input values' do
      import_methods.validate_multiselect_dropdown(multiselect_field, 'A&amp;B, &lt;Special&gt;', false, '')
      expect(import_methods.ms_value).to contain_exactly(1, 2)
      expect(import_methods.failed_items).to be_empty
    end

    it 'handles mixed valid and invalid values' do
      import_methods.validate_multiselect_dropdown(multiselect_field, 'A&B, Invalid', false, '')
      expect(import_methods.failed_items['Multiselect']).to be_present
    end

    it 'handles blank value' do
      import_methods.validate_multiselect_dropdown(multiselect_field, '', false, '')
      expect(import_methods.ms_value).to be_empty
    end

    it 'handles nil value' do
      import_methods.validate_multiselect_dropdown(multiselect_field, nil, false, '')
      expect(import_methods.ms_value).to be_empty
    end

    it 'sets error for required field with blank value' do
      multiselect_field['required'] = true
      import_methods.validate_multiselect_dropdown(multiselect_field, '', false, '')
      expect(import_methods.failed_items['Multiselect']).to be_present
    end

    it 'handles prefill mode with valid values' do
      import_methods.validate_multiselect_dropdown(multiselect_field, [1, 3], true, '')
      expect(import_methods.ms_value).to eq([1, 3])
    end
  end

  describe 'HTML entity normalization through real import call paths' do
    let(:dropdown_type) { ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown] }
    let(:custom_text_type) { ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text] }

    describe '#get_field_value with validate_dropdowns' do
      let(:escape_dd_field) do
        {
          'name' => 'esc_dd',
          'label' => 'Esc DD',
          'type' => dropdown_type,
          'required' => false,
          'choices' => [{ 'id' => 1, 'value' => 'A&amp;B' }],
          'field_options' => {}
        }
      end

      it 'accepts dropdown value after get_field_value escapes a plain CSV param with special chars' do
        import_methods.form_field_values = { esc_dd: 'A&B' }
        import_methods.failed_items = {}

        raw = import_methods.get_field_value(escape_dd_field)
        expect(raw).to eq('A&amp;B')

        result = import_methods.validate_dropdowns(escape_dd_field, raw, nil, false, {}, '')
        expect(result).to eq('A&amp;B')
        expect(import_methods.failed_items).to be_empty
      end
    end

    describe '#get_onb_field_data with isSection' do
      let(:section_child_field) do
        {
          'id' => 2,
          'name' => 'sec_child',
          'label' => 'Sec Child',
          'type' => custom_text_type,
          'required' => false,
          'deleted' => false,
          'custom' => true,
          'field_options' => {}
        }
      end

      let(:section_parent_field) do
        {
          'id' => 1,
          'name' => 'sec_parent',
          'label' => 'Sec Parent',
          'type' => dropdown_type,
          'required' => false,
          'deleted' => false,
          'custom' => true,
          'choices' => [{ 'id' => 1, 'value' => 'A&amp;B' }],
          'field_options' => {
            'isSection' => 'true',
            'section_info' => [
              { 'sectionChoices' => ['A&amp;B'], 'sectionFields' => [2] }
            ].to_json
          },
          'fields' => [section_child_field]
        }
      end

      it 'selects section via section_choice_matches when parent value is escaped from get_field_value' do
        import_methods.form_field_values = { sec_parent: 'A&B' }
        import_methods.failed_items = {}

        result = import_methods.get_onb_field_data(section_parent_field)

        expect(import_methods.failed_items).to be_empty
        expect(result[:options]).to eq('dynamic')
        expect(result[:options_meta].size).to eq(1)
        expect(result[:options_meta].first[:name]).to eq('sec_child')
      end
    end

  end

  describe 'HTML entity normalization helper methods' do
    describe '#decode_html_entities' do
      it 'decodes ampersand' do
        expect(import_methods.decode_html_entities('A&amp;B')).to eq('A&B')
      end

      it 'decodes less than' do
        expect(import_methods.decode_html_entities('&lt;Test')).to eq('<Test')
      end

      it 'decodes greater than' do
        expect(import_methods.decode_html_entities('Test&gt;')).to eq('Test>')
      end

      it 'decodes quotes' do
        expect(import_methods.decode_html_entities('&quot;Quoted&quot;')).to eq('"Quoted"')
      end

      it 'decodes apostrophes' do
        expect(import_methods.decode_html_entities("it&#39;s")).to eq("it's")
      end

      it 'handles plain text' do
        expect(import_methods.decode_html_entities('plain text')).to eq('plain text')
      end

      it 'handles nil' do
        expect(import_methods.decode_html_entities(nil)).to be_nil
      end
    end

    describe '#dropdown_choice_matches?' do
      let(:choices) do
        [
          { 'value' => 'A&amp;B' },
          { 'value' => '&lt;Test&gt;' },
          { 'value' => 'Plain' }
        ]
      end

      it 'matches plain value against encoded choice' do
        expect(import_methods.dropdown_choice_matches?(choices, 'A&B')).to be true
      end

      it 'matches encoded value against encoded choice' do
        expect(import_methods.dropdown_choice_matches?(choices, 'A&amp;B')).to be true
      end

      it 'matches angle brackets' do
        expect(import_methods.dropdown_choice_matches?(choices, '<Test>')).to be true
      end

      it 'matches plain values' do
        expect(import_methods.dropdown_choice_matches?(choices, 'Plain')).to be true
      end

      it 'returns false for non-existent value' do
        expect(import_methods.dropdown_choice_matches?(choices, 'Invalid')).to be false
      end
    end

    describe '#dropdown_value_included?' do
      let(:choice_values) { ['A&amp;B', '&lt;Test&gt;', 'Plain'] }

      it 'matches plain value against encoded list' do
        expect(import_methods.dropdown_value_included?(choice_values, 'A&B')).to be true
      end

      it 'matches angle bracket values' do
        expect(import_methods.dropdown_value_included?(choice_values, '<Test>')).to be true
      end

      it 'returns false for invalid value' do
        expect(import_methods.dropdown_value_included?(choice_values, 'Invalid')).to be false
      end

      it 'handles empty array' do
        expect(import_methods.dropdown_value_included?([], 'A&B')).to be false
      end

      it 'handles nil array' do
        expect(import_methods.dropdown_value_included?(nil, 'A&B')).to be false
      end
    end

    describe '#find_matching_choice' do
      let(:choices) do
        [
          { 'value' => 'A&amp;B', 'id' => 1 },
          { 'value' => 'Plain', 'id' => 2 }
        ]
      end

      it 'returns matching choice hash with plain value against encoded choice' do
        result = import_methods.find_matching_choice(choices, 'A&B')
        expect(result).to eq({ 'value' => 'A&amp;B', 'id' => 1 })
      end

      it 'returns nil for non-existent value' do
        expect(import_methods.find_matching_choice(choices, 'Invalid')).to be_nil
      end

      it 'returns nil for blank inputs' do
        expect(import_methods.find_matching_choice(choices, nil)).to be_nil
        expect(import_methods.find_matching_choice(nil, 'A&B')).to be_nil
      end
    end

    describe '#build_normalized_choices_hash' do
      let(:choices) do
        [
          { 'value' => 'A&amp;B', 'id' => 1 },
          { 'value' => 'Plain', 'id' => 2 }
        ]
      end

      it 'maps both encoded and decoded values to same ID' do
        hash = import_methods.build_normalized_choices_hash(choices)
        expect(hash['A&amp;B']).to eq(1)
        expect(hash['A&B']).to eq(1)
        expect(hash['Plain']).to eq(2)
      end

      it 'handles empty choices' do
        expect(import_methods.build_normalized_choices_hash([])).to eq({})
      end

      it 'handles nil choices' do
        expect(import_methods.build_normalized_choices_hash(nil)).to eq({})
      end
    end

    describe '#normalized_hash_fetch' do
      let(:hash) { { 'A&amp;B' => 'value1', 'Plain' => 'value2' } }

      it 'fetches with plain key against encoded hash key' do
        expect(import_methods.normalized_hash_fetch(hash, 'A&B')).to eq('value1')
      end

      it 'fetches with encoded key' do
        expect(import_methods.normalized_hash_fetch(hash, 'A&amp;B')).to eq('value1')
      end

      it 'fetches plain keys directly' do
        expect(import_methods.normalized_hash_fetch(hash, 'Plain')).to eq('value2')
      end

      it 'returns nil for non-existent key' do
        expect(import_methods.normalized_hash_fetch(hash, 'Invalid')).to be_nil
      end

      it 'handles nil hash' do
        expect(import_methods.normalized_hash_fetch(nil, 'A&B')).to be_nil
      end
    end

    describe '#section_choice_matches?' do
      let(:section_choices) { ['A&amp;B', '&lt;Test&gt;', 'Plain'] }

      it 'matches plain value against encoded section choice' do
        expect(import_methods.section_choice_matches?(section_choices, 'A&B')).to be true
      end

      it 'matches angle bracket values' do
        expect(import_methods.section_choice_matches?(section_choices, '<Test>')).to be true
      end

      it 'returns false for invalid value' do
        expect(import_methods.section_choice_matches?(section_choices, 'Invalid')).to be false
      end

      it 'handles empty array' do
        expect(import_methods.section_choice_matches?([], 'A&B')).to be false
      end
    end
  end
end

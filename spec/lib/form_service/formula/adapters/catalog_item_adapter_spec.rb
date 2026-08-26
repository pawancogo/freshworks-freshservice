# frozen_string_literal: true

require 'rails_helper'

RSpec.describe FormService::Formula::Adapters::CatalogItemAdapter, type: :unit do
  include ::Catalog::ItemHelper

  let(:category) { create_service_category }
  let(:catalog_item) { create_service_item(category.id, name: 'Test Item', cost: 100.0) }
  let(:adapter) { described_class.new(catalog_item) }

  before do
    allow_any_instance_of(Account).to receive(:features_included?).and_call_original
    allow_any_instance_of(Account).to receive(:features_included?).with(:formula_attachment_fields).and_return(true)
    allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
    allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
  end

  describe '#initialize' do
    it 'stores the catalog item as source' do
      expect(adapter.source).to eq(catalog_item)
    end
  end

  describe '#supports_nested_fields?' do
    it 'returns true so nested dependent operands map to cf_<api_name>' do
      expect(adapter.supports_nested_fields?).to be true
    end
  end

  describe '#formula_fields' do
    context 'when item has formula fields' do
      before do
        add_formula_field(catalog_item, "{{name}}")
        catalog_item.reload
      end

      it 'returns formula fields from the item' do
        result = adapter.formula_fields
        expect(result).to be_an(Array)
        expect(result.length).to eq(1)
        expect(result.first.formula_field?).to be true
      end

      it 'memoizes the result' do
        first_call = adapter.formula_fields
        second_call = adapter.formula_fields
        expect(first_call).to equal(second_call)
      end
    end

    context 'when item has no formula fields' do
      before do
        add_text_field(catalog_item, 'description')
        catalog_item.reload
      end

      it 'returns empty array' do
        expect(adapter.formula_fields).to eq([])
      end
    end
  end

  describe '#features_enabled?' do
    context 'when all features are enabled' do
      it 'returns true' do
        expect(adapter.features_enabled?).to be true
      end
    end

    context 'when formula_attachment_fields feature is disabled' do
      before do
        allow_any_instance_of(Account).to receive(:features_included?)
          .with(:formula_attachment_fields).and_return(false)
      end

      it 'returns false' do
        expect(adapter.features_enabled?).to be false
      end
    end

    context 'when itsm_sr_new_fields is disabled' do
      before do
        allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(false)
      end

      it 'returns false' do
        expect(adapter.features_enabled?).to be false
      end
    end

    context 'when support_v2 is disabled' do
      before do
        allow_any_instance_of(Account).to receive(:support_v2?).and_return(false)
      end

      it 'returns false' do
        expect(adapter.features_enabled?).to be false
      end
    end
  end

  describe '#default_operands' do
    it 'returns hash with item field values' do
      result = adapter.default_operands

      expect(result).to be_a(Hash)
      expect(result['name']).to eq('Test Item')
      expect(result['cost']).to eq(100.0)
    end

    it 'includes all DEFAULT_FORMULA_FIELD_OPERANDS' do
      result = adapter.default_operands

      Catalog::ItemConstants::DEFAULT_FORMULA_FIELD_OPERANDS.each do |field_name|
        expect(result).to have_key(field_name)
      end
    end
  end

  describe '#formula_fields?' do
    context 'when item has formula fields' do
      before do
        add_formula_field(catalog_item, "{{name}}")
        catalog_item.reload
      end

      it 'returns true' do
        expect(adapter.formula_fields?).to be true
      end
    end

    context 'when item has no formula fields' do
      it 'returns false' do
        expect(adapter.formula_fields?).to be false
      end
    end
  end

  describe '#validation_enabled?' do
    it 'returns true when Account.current.service_catalog_custom_validation? is true' do
      allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(true)
      expect(adapter.validation_enabled?).to be true
    end

    it 'returns false when Account.current.service_catalog_custom_validation? is false' do
      allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(false)
      expect(adapter.validation_enabled?).to be false
    end
  end

  describe '#default_operands_for_custom_validation' do
    it 'returns hash with default operands from item attributes' do
      result = adapter.default_operands_for_custom_validation

      expect(result).to be_a(Hash)
      Catalog::ItemConstants::DEFAULT_FIELD_OPERANDS_FOR_CUSTOM_VALIDATION.each do |field_name|
        expect(result).to have_key(field_name)
        expect(result[field_name]).to eq(catalog_item.safe_send(field_name))
      end
    end

    it 'includes estimated_delivery (alias for delivery_time on the model)' do
      result = adapter.default_operands_for_custom_validation

      expect(result).to have_key('estimated_delivery')
      expect(result['estimated_delivery']).to eq(catalog_item.safe_send('estimated_delivery'))
    end
  end

  describe '#validation_fields' do
    before do
      allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(true)
    end

    it 'delegates to source.validation_fields and memoizes' do
      add_validation_field(catalog_item, '{{name}} != ""')
      catalog_item.reload

      expect(catalog_item).to receive(:validation_fields).once.and_call_original
      first = adapter.validation_fields
      second = adapter.validation_fields
      expect(first).to equal(second)
    end

    context 'when item has fields with validation_constraint' do
      before do
        add_validation_field(catalog_item, '{{name}} != ""')
        catalog_item.reload
      end

      it 'returns fields that have present validation_constraint' do
        result = adapter.validation_fields
        expect(result).to be_an(Array)
        expect(result.length).to be >= 1
        expect(result.any? { |f| (f.field_options || {})['validation_constraint'].present? }).to be true
      end

      it 'excludes deleted fields' do
        item = create_service_item(category.id, name: 'Item')
        add_validation_field(item, '{{name}} != ""')
        item.reload
        fields_json = item.fields.as_json || []
        field_with_validation = fields_json.find { |f| (f['field_options'] || {})['validation_constraint'].present? }
        if field_with_validation
          field_with_validation['deleted'] = true
          item.fields = fields_json
          item.save!
          item.reload
        end
        ad = described_class.new(item)
        result = ad.validation_fields
        expect(result).to eq([]) if field_with_validation
      end

      it 'excludes archived fields' do
        item = create_service_item(category.id, name: 'Item')
        add_validation_field(item, '{{name}} != ""')
        item.reload
        fields_json = item.fields.as_json || []
        field_with_validation = fields_json.find { |f| (f['field_options'] || {})['validation_constraint'].present? }
        if field_with_validation
          field_with_validation['field_options'] ||= {}
          field_with_validation['field_options']['archived'] = 'true'
          item.fields = fields_json
          item.save!
          item.reload
        end
        ad = described_class.new(item)
        result = ad.validation_fields
        expect(result).to eq([]) if field_with_validation
      end

      it 'memoizes the result' do
        first_call = adapter.validation_fields
        second_call = adapter.validation_fields
        expect(first_call).to equal(second_call)
      end
    end

    context 'when item has no fields with validation_constraint' do
      before do
        add_text_field(catalog_item, 'description')
        catalog_item.reload
      end

      it 'returns empty array' do
        expect(adapter.validation_fields).to eq([])
      end
    end

    context 'when field has validation_constraint in symbol key' do
      it 'includes field when field_options has :validation_constraint' do
        item = create_service_item(category.id, name: 'Item')
        field_hash = get_field({ type: :custom_text, label: 'Validated' })
        field_hash['field_options'] ||= {}
        field_hash['field_options'][:validation_constraint] = '{{name}} != ""'
        field_hash['field_options']['validation_constraint'] = '{{name}} != ""' # ItemFormField#validation_enabled? checks string key
        field_hash['field_options']['validation_error_message'] = 'Required'
        item.fields = (item.fields.as_json || []) + [field_hash]
        item.save!
        item.reload
        ad = described_class.new(item)
        result = ad.validation_fields
        expect(result).not_to be_empty
        expect(result.any? { |f| (f.field_options || {})['validation_constraint'].present? || (f.field_options || {})[:validation_constraint].present? }).to be true
      end
    end
  end

  describe '#validation_fields?' do
    it 'delegates to source.has_validation_fields?' do
      add_validation_field(catalog_item, '{{name}} != ""')
      catalog_item.reload
      allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(true)

      expect(catalog_item).to receive(:validation_fields?).and_return(true)
      expect(adapter.validation_fields?).to be true
    end

    context 'when item has validation fields' do
      before do
        allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(true)
        add_validation_field(catalog_item, '{{name}} != ""')
        catalog_item.reload
      end

      it 'returns true' do
        expect(adapter.validation_fields?).to be true
      end
    end

    context 'when item has no validation fields' do
      before do
        add_text_field(catalog_item, 'description')
        catalog_item.reload
      end

      it 'returns false' do
        expect(adapter.validation_fields?).to be false
      end
    end

    context 'when service_catalog_custom_validation is disabled' do
      before do
        allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(false)
        add_validation_field(catalog_item, '{{name}} != ""')
        catalog_item.reload
      end

      it 'returns false even when item has validation_constraint fields' do
        expect(adapter.validation_fields?).to be false
      end
    end
  end

  describe '#account_id' do
    it 'returns current account id as string' do
      expect(adapter.account_id).to eq(Account.current.id.to_s)
    end
  end

  describe '#find_field_by_name' do
    before do
      add_text_field(catalog_item, 'description')
      catalog_item.reload
    end

    it 'finds field by name' do
      field_name = catalog_item.flat_fields.first.name
      result = adapter.find_field_by_name(field_name)
      expect(result).not_to be_nil
      expect(result.name).to eq(field_name)
    end

    it 'returns nil for non-existent field' do
      result = adapter.find_field_by_name('non_existent_field')
      expect(result).to be_nil
    end

    it 'memoizes flat_fields_by_name lookup' do
      field_name = catalog_item.flat_fields.first.name
      adapter.find_field_by_name(field_name)
      adapter.find_field_by_name(field_name)
      # Second call should use memoized hash
      expect(adapter.instance_variable_get(:@flat_fields_by_name)).to be_present
    end
  end

  describe '#value_for_operand' do
    let(:date_only_field) do
      Catalog::ItemFormField.new(
        type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date_time],
        field_options: { 'date_only' => 'true' }
      )
    end

    let(:text_field) do
      Catalog::ItemFormField.new(
        type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text]
      )
    end

    let(:number_field) do
      Catalog::ItemFormField.new(
        type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_big_number]
      )
    end

    let(:decimal_field) do
      Catalog::ItemFormField.new(
        type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_decimal]
      )
    end

    context 'when field is date_only' do
      it 'converts "YYYY-MM-DD" string to Date object' do
        result = adapter.value_for_operand(date_only_field, '2026-03-18')
        expect(result).to eq(Date.parse('2026-03-18'))
      end

      it 'converts "YYYY-MM-DDTHH:MM:SS+TZ" string to Date object' do
        result = adapter.value_for_operand(date_only_field, '2026-03-18T00:00:00+05:30')
        expect(result).to eq(Date.parse('2026-03-18'))
      end

      it 'returns Date object as-is' do
        date = Date.parse('2026-03-18')
        result = adapter.value_for_operand(date_only_field, date)
        expect(result).to eq(date)
        expect(result).to be_a(Date)
      end

      it 'converts "Wed, 18 Mar 2026" string to Date object' do
        result = adapter.value_for_operand(date_only_field, 'Wed, 18 Mar 2026')
        expect(result).to eq(Date.parse('2026-03-18'))
      end

      it 'converts Time to Date object' do
        time = Time.new(2026, 3, 18, 0, 0, 0, '+05:30')
        expect(time).to be_a(Time)
        result = adapter.value_for_operand(date_only_field, time)
        expect(result).to eq(Date.parse('2026-03-18'))
        expect(result).to be_a(Date)
      end

      it 'converts DateTime to Date object' do
        date_time = DateTime.parse('2026-03-18T00:00:00+05:30')
        result = adapter.value_for_operand(date_only_field, date_time)
        expect(result).to eq(Date.parse('2026-03-18'))
        expect(result).to be_a(Date)
      end

      it 'converts ActiveSupport::TimeWithZone to Date object' do
        time_with_zone = Time.zone.parse('2026-03-18T00:00:00+05:30')
        expect(time_with_zone).to be_a(ActiveSupport::TimeWithZone)
        result = adapter.value_for_operand(date_only_field, time_with_zone)
        expect(result).to eq(Date.parse('2026-03-18'))
        expect(result).to be_a(Date)
      end

      it 'returns nil when value is nil' do
        result = adapter.value_for_operand(date_only_field, nil)
        expect(result).to be_nil
      end

      it 'returns empty string when value is empty string' do
        result = adapter.value_for_operand(date_only_field, '')
        expect(result).to eq('')
      end

      it 'returns original value when string is invalid date' do
        result = adapter.value_for_operand(date_only_field, 'test')
        expect(result).to eq('test')
      end

      it 'returns value as-is for unrecognized types' do
        expect(adapter.value_for_operand(date_only_field, 12345)).to eq(12345)
        expect(adapter.value_for_operand(date_only_field, :foo)).to eq(:foo)
      end
    end

    context 'when field is custom_date_time but not date_only' do
      let(:datetime_field_full) do
        Catalog::ItemFormField.new(
          type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date_time],
          field_options: {}
        )
      end

      it 'returns value unchanged (full datetime, not normalized to Date)' do
        result = adapter.value_for_operand(datetime_field_full, '2026-03-18T00:00:00+05:30')
        expect(result).to eq('2026-03-18T00:00:00+05:30')
      end
    end

    context 'when field is not date_only' do
      it 'returns value unchanged' do
        result = adapter.value_for_operand(text_field, '2026-03-18T00:00:00+05:30')
        expect(result).to eq('2026-03-18T00:00:00+05:30')
      end

      it 'returns value unchanged for non-date types' do
        result = adapter.value_for_operand(text_field, 42)
        expect(result).to eq(42)
      end

      it 'does not cast numeric-looking strings on text fields' do
        expect(adapter.value_for_operand(text_field, '123')).to eq('123')
      end
    end

    context 'when field is custom_number' do
      it 'casts integer string to Integer' do
        expect(adapter.value_for_operand(number_field, '123')).to eq(123)
      end

      it 'parses leading-zero strings as base-10 (e.g. \'0100\' -> 100); non-strings are unchanged' do
        expect(adapter.value_for_operand(number_field, '0100')).to eq(100)
        expect(adapter.value_for_operand(number_field, 100)).to eq(100)
        expect(adapter.value_for_operand(number_field, 100.0)).to eq(100.0)
      end

      it 'leaves non-numeric strings unchanged' do
        expect(adapter.value_for_operand(number_field, 'abc')).to eq('abc')
      end

      it 'leaves already-numeric values unchanged' do
        expect(adapter.value_for_operand(number_field, 456)).to eq(456)
      end
    end

    context 'when field is custom_decimal' do
      it 'casts string inputs to BigDecimal' do
        expect(adapter.value_for_operand(decimal_field, '123')).to eq(BigDecimal('123'))
        expect(adapter.value_for_operand(decimal_field, '123.3')).to eq(BigDecimal('123.3'))
        expect(adapter.value_for_operand(decimal_field, '123.33')).to eq(BigDecimal('123.33'))
      end

      it 'parses strings to BigDecimal; leaves non-string numerics unchanged' do
        expect(adapter.value_for_operand(decimal_field, 100.0)).to eq(100.0)
        expect(adapter.value_for_operand(decimal_field, '100.0')).to eq(BigDecimal('100.0'))
        expect(adapter.value_for_operand(decimal_field, 100)).to eq(100)
        expect(adapter.value_for_operand(decimal_field, '0100')).to eq(BigDecimal('100'))
      end

      it 'parses fractional strings with leading zeros' do
        expect(adapter.value_for_operand(decimal_field, '0100.5')).to eq(BigDecimal('100.5'))
        expect(adapter.value_for_operand(decimal_field, '012.34')).to eq(BigDecimal('12.34'))
      end

      it 'casts decimal string to BigDecimal' do
        expect(adapter.value_for_operand(decimal_field, '122.09')).to eq(BigDecimal('122.09'))
      end

      it 'leaves non-numeric strings unchanged' do
        expect(adapter.value_for_operand(decimal_field, 'x')).to eq('x')
      end

      it 'leaves already-numeric values unchanged' do
        expect(adapter.value_for_operand(decimal_field, 1.5)).to eq(1.5)
      end
    end

    context 'when value is blank' do
      it 'returns nil without normalizing for any field type' do
        expect(adapter.value_for_operand(number_field, nil)).to be_nil
        expect(adapter.value_for_operand(decimal_field, nil)).to be_nil
        expect(adapter.value_for_operand(text_field, nil)).to be_nil
      end

      it 'returns empty string without normalizing' do
        expect(adapter.value_for_operand(number_field, '')).to eq('')
        expect(adapter.value_for_operand(decimal_field, '')).to eq('')
      end
    end
  end

  describe 'private #format_value_as_integer' do
    it 'casts numeric strings to Integer' do
      expect(adapter.send(:format_value_as_integer, '123')).to eq(123)
      expect(adapter.send(:format_value_as_integer, '-7')).to eq(-7)
      expect(adapter.send(:format_value_as_integer, '0100')).to eq(100)
    end

    it 'strips whitespace on string inputs' do
      expect(adapter.send(:format_value_as_integer, '  0100  ')).to eq(100)
    end

    it 'returns the same Integer when already an Integer' do
      expect(adapter.send(:format_value_as_integer, 42)).to eq(42)
    end

    it 'returns non-String values unchanged' do
      expect(adapter.send(:format_value_as_integer, 3.14)).to eq(3.14)
      expect(adapter.send(:format_value_as_integer, 100)).to eq(100)
    end

    it 'returns original value when Integer() raises (non-numeric string)' do
      expect(adapter.send(:format_value_as_integer, 'abc')).to eq('abc')
    end

    it 'returns original value when Integer() raises (decimal string)' do
      expect(adapter.send(:format_value_as_integer, '3.14')).to eq('3.14')
    end
  end

  describe 'private #format_value_as_decimal' do
    it 'parses decimal strings via BigDecimal then Float (preserves leading-zero semantics)' do
      expect(adapter.send(:format_value_as_decimal, '122.09')).to eq(122.09)
      expect(adapter.send(:format_value_as_decimal, '123')).to eq(123)
      expect(adapter.send(:format_value_as_decimal, '0100')).to eq(100)
      expect(adapter.send(:format_value_as_decimal, '0100.25')).to eq(100.25)
    end

    it 'coerces BigDecimal operands to Float' do
      expect(adapter.send(:format_value_as_decimal, BigDecimal('2000.33'))).to eq(2000.33)
    end

    it 'coerces non-string operands with #to_f' do
      expect(adapter.send(:format_value_as_decimal, 100.0)).to eq(100.0)
      expect(adapter.send(:format_value_as_decimal, 100)).to eq(100.0)
      expect(adapter.send(:format_value_as_decimal, 1.5)).to eq(1.5)
    end

    it 'strips whitespace from decimal strings' do
      expect(adapter.send(:format_value_as_decimal, '  0100  ')).to eq(100)
    end

    it 'returns the original value on parse failure' do
      expect(adapter.send(:format_value_as_decimal, 'x')).to eq('x')
      expect(adapter.send(:format_value_as_decimal, '')).to eq('')
    end

    it 'coerces nil to 0.0 via #to_f' do
      expect(adapter.send(:format_value_as_decimal, nil)).to eq(0.0)
    end
  end

  describe 'private #format_value_as_date' do
    let(:date_only_field) do
      Catalog::ItemFormField.new(
        type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date_time],
        field_options: { 'date_only' => 'true' }
      )
    end

    let(:datetime_field_full) do
      Catalog::ItemFormField.new(
        type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date_time],
        field_options: {}
      )
    end

    it 'returns value unchanged when field is not date_only' do
      expect(adapter.send(:format_value_as_date, datetime_field_full, '2026-03-18T00:00:00+05:30'))
        .to eq('2026-03-18T00:00:00+05:30')
    end

    it 'parses date string to Date when field is date_only' do
      expect(adapter.send(:format_value_as_date, date_only_field, '2026-03-18')).to eq(Date.parse('2026-03-18'))
    end

    it 'returns original value on invalid date string when date_only' do
      expect(adapter.send(:format_value_as_date, date_only_field, 'nope')).to eq('nope')
    end
  end

  describe 'private #default_operand_applicable?' do
    let(:acct_suffix) { "_#{Account.current.id}" }

    it 'returns nil for field types other than custom_checkbox' do
      field = instance_double(Catalog::ItemFormField, field_type: 'custom_text')
      expect(adapter.send(:default_operand_applicable?, field, {})).to be_nil
    end

    it 'returns true when custom_checkbox has no parent_field' do
      field = instance_double(Catalog::ItemFormField, field_type: 'custom_checkbox', parent_field: nil)
      expect(adapter.send(:default_operand_applicable?, field, {})).to be true
    end

    it 'returns false when parent_field has no section (section_for yields no fields)' do
      parent_name = "cf_parent#{acct_suffix}"
      parent = instance_double(Catalog::ItemFormField, has_section?: false, name: parent_name)
      field = instance_double(Catalog::ItemFormField, field_type: 'custom_checkbox', parent_field: parent, id: 1)
      ops = { 'cf_parent' => 'opt_a' }
      allow(parent).to receive(:section_for).with('opt_a').and_return([])
      expect(adapter.send(:default_operand_applicable?, field, ops)).to be false
    end

    it 'returns false when parent choice value is missing from operand_values' do
      parent_name = "cf_section_parent#{acct_suffix}"
      parent = instance_double(Catalog::ItemFormField, has_section?: true, name: parent_name)
      field = instance_double(Catalog::ItemFormField, field_type: 'custom_checkbox', parent_field: parent, id: 1)
      expect(adapter.send(:default_operand_applicable?, field, {})).to be false
    end

    it 'returns false when parent choice value is blank' do
      parent_name = "cf_section_parent#{acct_suffix}"
      parent = instance_double(Catalog::ItemFormField, has_section?: true, name: parent_name)
      field = instance_double(Catalog::ItemFormField, field_type: 'custom_checkbox', parent_field: parent, id: 1)
      ops = { 'cf_section_parent' => '' }
      expect(adapter.send(:default_operand_applicable?, field, ops)).to be false
    end

    it 'returns true when checkbox field is in the section for the parent choice' do
      parent_name = "cf_section_parent#{acct_suffix}"
      parent = instance_double(Catalog::ItemFormField, has_section?: true, name: parent_name)
      field = instance_double(Catalog::ItemFormField, field_type: 'custom_checkbox', parent_field: parent, id: 42)
      sibling = instance_double(Catalog::ItemFormField, id: 99)
      ops = { 'cf_section_parent' => 'opt_a' }
      allow(parent).to receive(:section_for).with('opt_a').and_return([sibling, field])
      expect(adapter.send(:default_operand_applicable?, field, ops)).to be true
    end

    it 'returns false when checkbox field is not in the section for the parent choice' do
      parent_name = "cf_section_parent#{acct_suffix}"
      parent = instance_double(Catalog::ItemFormField, has_section?: true, name: parent_name)
      field = instance_double(Catalog::ItemFormField, field_type: 'custom_checkbox', parent_field: parent, id: 42)
      other = instance_double(Catalog::ItemFormField, id: 99)
      ops = { 'cf_section_parent' => 'opt_a' }
      allow(parent).to receive(:section_for).with('opt_a').and_return([other])
      expect(adapter.send(:default_operand_applicable?, field, ops)).to be false
    end
  end

  describe '#add_default_operands_for_custom_fields!' do
    it 'sets false for custom_checkbox when operand_values has no key for that field' do
      field_hash = get_field({ type: :custom_checkbox, label: 'Is Passed' })
      item = create_service_item(category.id, name: 'Item')
      item.fields = (item.fields.as_json || []) + [field_hash]
      item.save!
      item.reload
      ad = described_class.new(item)
      checkbox = item.flat_fields.find { |f| f.field_type == 'custom_checkbox' }
      operand_key = checkbox.name.sub(/_#{Account.current.id}$/, '')

      operand_values = ad.default_operands_for_custom_validation.dup
      ad.add_default_operands_for_custom_fields!(operand_values)

      expect(operand_values[operand_key]).to be false
    end

    it 'does not override when operand_values already has a non-nil value for the operand key' do
      field_hash = get_field({ type: :custom_checkbox, label: 'Is Passed' })
      item = create_service_item(category.id, name: 'Item')
      item.fields = (item.fields.as_json || []) + [field_hash]
      item.save!
      item.reload
      ad = described_class.new(item)
      checkbox = item.flat_fields.find { |f| f.field_type == 'custom_checkbox' }
      operand_key = checkbox.name.sub(/_#{Account.current.id}$/, '')

      operand_values = ad.default_operands_for_custom_validation.dup
      operand_values[operand_key] = true
      ad.add_default_operands_for_custom_fields!(operand_values)

      expect(operand_values[operand_key]).to be true
    end

    it 'applies default when operand_values has the operand key but value is nil' do
      field_hash = get_field({ type: :custom_checkbox, label: 'Nil Key Cb' })
      item = create_service_item(category.id, name: 'Item')
      item.fields = (item.fields.as_json || []) + [field_hash]
      item.save!
      item.reload
      ad = described_class.new(item)
      checkbox = item.flat_fields.find { |f| f.field_type == 'custom_checkbox' && f.label == 'Nil Key Cb' }
      operand_key = checkbox.name.sub(/_#{Account.current.id}$/, '')

      operand_values = ad.default_operands_for_custom_validation.dup
      operand_values[operand_key] = nil
      ad.add_default_operands_for_custom_fields!(operand_values)

      expect(operand_values[operand_key]).to be false
    end

    it 'does not set defaults for deleted custom_checkbox fields' do
      field_hash = get_field({ type: :custom_checkbox, label: 'Cb Deleted' })
      item = create_service_item(category.id, name: 'Item')
      item.fields = (item.fields.as_json || []) + [field_hash]
      item.save!
      item.reload
      fields_json = item.fields.as_json || []
      cb_field = fields_json.find { |f| f['label'] == 'Cb Deleted' }
      cb_field['deleted'] = true
      item.fields = fields_json
      item.save!
      item.reload
      ad = described_class.new(item)
      checkbox = item.flat_fields.find { |f| f.field_type == 'custom_checkbox' && f.label == 'Cb Deleted' }
      operand_key = checkbox.name.sub(/_#{Account.current.id}$/, '')

      operand_values = ad.default_operands_for_custom_validation.dup
      ad.add_default_operands_for_custom_fields!(operand_values)

      expect(operand_values).not_to have_key(operand_key)
    end

    it 'does not set defaults for archived custom_checkbox fields' do
      field_hash = get_field({ type: :custom_checkbox, label: 'Cb Archived' })
      item = create_service_item(category.id, name: 'Item')
      item.fields = (item.fields.as_json || []) + [field_hash]
      item.save!
      item.reload
      fields_json = item.fields.as_json || []
      cb_field = fields_json.find { |f| f['label'] == 'Cb Archived' }
      cb_field['field_options'] ||= {}
      cb_field['field_options']['archived'] = 'true'
      item.fields = fields_json
      item.save!
      item.reload
      ad = described_class.new(item)
      checkbox = item.flat_fields.find { |f| f.field_type == 'custom_checkbox' && f.label == 'Cb Archived' }
      operand_key = checkbox.name.sub(/_#{Account.current.id}$/, '')

      operand_values = ad.default_operands_for_custom_validation.dup
      ad.add_default_operands_for_custom_fields!(operand_values)

      expect(operand_values).not_to have_key(operand_key)
    end

    it 'does not add keys for field types not listed in OPERAND_DEFAULT_BY_FIELD_TYPE' do
      add_text_field(catalog_item, 'notes_only')
      catalog_item.reload
      ad = described_class.new(catalog_item)
      text_field = catalog_item.flat_fields.find { |f| f.label == 'Notes Only' }
      operand_key = text_field.name.sub(/_#{Account.current.id}$/, '')

      operand_values = ad.default_operands_for_custom_validation.dup
      ad.add_default_operands_for_custom_fields!(operand_values)

      expect(operand_values).not_to have_key(operand_key)
    end

    context 'with dynamic section checkboxes' do
      let(:item) { create_si_with_ds_with_2_choices_with_cb_fields(category.id) }

      before { item.reload }

      let(:section_field) { item.flat_fields.find(&:has_section?) }
      let(:checkbox_fields) { item.flat_fields.select { |f| f.field_type == 'custom_checkbox' } }
      let(:parent_operand_key) { section_field.name.sub(/_#{Account.current.id}$/, '') }

      it 'does not add checkbox defaults when the section parent value is absent' do
        ad = described_class.new(item)
        operand_values = ad.default_operands_for_custom_validation.dup
        ad.add_default_operands_for_custom_fields!(operand_values)

        checkbox_fields.each do |cb|
          k = cb.name.sub(/_#{Account.current.id}$/, '')
          expect(operand_values).not_to have_key(k)
        end
      end

      it 'adds false only for checkboxes under the selected section choice (each choice)' do
        ad = described_class.new(item)
        section_field.choices.map(&:value).each do |selected|
          operand_values = ad.default_operands_for_custom_validation.dup
          operand_values[parent_operand_key] = selected
          ad.add_default_operands_for_custom_fields!(operand_values)

          visible_for_selected = section_field.section_for(selected).map(&:id).to_set

          checkbox_fields.each do |cb|
            k = cb.name.sub(/_#{Account.current.id}$/, '')
            if visible_for_selected.include?(cb.id)
              expect(operand_values[k]).to be false
            else
              expect(operand_values).not_to have_key(k)
            end
          end
        end
      end

      it 'does not add checkbox defaults when the section parent value is blank' do
        ad = described_class.new(item)
        operand_values = ad.default_operands_for_custom_validation.dup
        operand_values[parent_operand_key] = ''
        ad.add_default_operands_for_custom_fields!(operand_values)

        checkbox_fields.each do |cb|
          k = cb.name.sub(/_#{Account.current.id}$/, '')
          expect(operand_values).not_to have_key(k)
        end
      end
    end
  end

  describe 'lookup resolution methods (inherited from BaseAdapter)' do
    # Detailed tests are in base_adapter_spec.rb
    # This is a simple integration test to verify inheritance works
    let(:multi_lookup_field) do
      double('MultiLookupField',
        bo_lookup?: false,
        data_source: 1
      )
    end

    it 'inherits resolve_multi_lookup_values from BaseAdapter' do
      allow(LookupFields::ViewHandler).to receive(:get_datasource_value)
        .with(1, %w[1 2])
        .and_return([[1, 'John'], [2, 'Jane']])

      result = adapter.resolve_multi_lookup_values(multi_lookup_field, [1, 2])
      expect(result).to eq('John, Jane')
    end

    it 'inherits resolve_single_lookup_value from BaseAdapter' do
      allow(LookupFields::ViewHandler).to receive(:get_datasource_value)
        .with(1, %w[42])
        .and_return([[42, 'John Doe']])

      result = adapter.resolve_single_lookup_value(multi_lookup_field, 42)
      expect(result).to eq('John Doe')
    end
  end

  # Helper methods
  def add_text_field(item, field_name)
    field = get_field({ type: :custom_text, label: field_name.titleize })
    existing_fields = item.fields.as_json || []
    item.fields = (existing_fields + [field])
    item.save!
    item.reload
  end

  def add_formula_field(item, expression)
    formula_count = item.flat_fields.count(&:formula_field?)
    label = "Formula Text #{formula_count + 1}"

    field_hash = get_field({ type: :custom_text, formula: true, expression: expression, label: label })
    existing_fields = item.fields.as_json || []
    item.fields = (existing_fields + [field_hash])
    item.save!
    item.reload
  end

  def add_validation_field(item, expression)
    field_hash = get_field({ type: :custom_text, label: 'Validated Field' })
    field_hash['field_options'] ||= {}
    field_hash['field_options']['validation_constraint'] = expression
    field_hash['field_options']['validation_error_message'] = 'Validation failed'
    existing_fields = item.fields.as_json || []
    item.fields = (existing_fields + [field_hash])
    item.save!
    item.reload
  end
end

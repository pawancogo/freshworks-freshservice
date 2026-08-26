# frozen_string_literal: true
require 'spec_helper'
RSpec.describe Catalog::FormservMethods, type: :model do
  include Catalog::ItemHelper

  # Simple dummy class to access the module's private methods
  class DummyFormserv
    include Catalog::FormservMethods
    include Catalog::ItemApiMethods
  end

  let(:dummy) { DummyFormserv.new }

  describe '#formserv_fields' do
    it 'normalizes allowed_file_types for attachment fields' do
      cf = double('CustomField',
        lookup_field?: false,
        regex_validation_field?: false,
        custom_validation_field?: false,
        has_section?: false,
        multi_lookup_field?: false,
        attachment_field?: true,
        derived: false,
        field_options: { 'allowed_file_types' => [' PDF ', 'doc', '.XLS ', 'JPG', 'jpg'].to_json },
        deserialize_file_types: ['pdf', 'doc', '.xls', 'jpg']
      )

      dummy.instance_variable_set(:@custom_fields, [cf])

      dummy.send(:formserv_fields)

      expect(cf.field_options['allowed_file_types']).to match_array(['pdf', 'doc', '.xls', 'jpg'])
    end

    it 'normalizes allowed_file_types for attachment fields inside section' do
      sec_field = double('SectionChildField',
        lookup_field?: false,
        regex_validation_field?: false,
        custom_validation_field?: false,
        multi_lookup_field?: false,
        attachment_field?: true,
        formula_field?: false,
        name: 'cf_sec_attachment',
        field_options: { 'allowed_file_types' => [' PDF ', 'doc', '.XLS ', 'JPG', 'jpg'] },
        deserialize_file_types: ['pdf', 'doc', '.xls', 'jpg']
      )
      section_cf = double('SectionField',
        lookup_field?: false,
        regex_validation_field?: false,
        custom_validation_field?: false,
        has_section?: true,
        multi_lookup_field?: false,
        attachment_field?: false,
        formula_field?: false,
        derived: false,
        reference: nil,
        name: 'section_cf',
        field_options: {},
        fields: [sec_field]
      )
      dummy.instance_variable_set(:@item, double('CatalogItem', id: 1))
      dummy.instance_variable_set(:@custom_fields, [section_cf])
      allow(::ExpressionPlaceholderValidationService).to receive(:call).and_return({ success: true, errors: [] })
      dummy.send(:formserv_fields)

      expect(sec_field.field_options['allowed_file_types']).to match_array(['pdf', 'doc', '.xls', 'jpg'])
    end

    it 'converts formula expression to liquid format for formula fields inside section (line 104)' do
      sec_formula_field = double('SectionFormulaField',
        regex_validation_field?: false,
        custom_validation_field?: false,
        lookup_field?: false,
        multi_lookup_field?: false,
        attachment_field?: false,
        formula_field?: true,
        name: 'cf_formula',
        field_options: { 'expr' => 'concat(#{name}, #{cf_field})' }
      )
      allow(sec_formula_field).to receive(:dig).with('field_options').and_return(sec_formula_field.field_options)

      section_cf = double('SectionField',
        lookup_field?: false,
        regex_validation_field?: false,
        custom_validation_field?: false,
        has_section?: true,
        multi_lookup_field?: false,
        attachment_field?: false,
        formula_field?: false,
        derived: false,
        reference: nil,
        name: 'section_cf',
        field_options: {},
        fields: [sec_formula_field]
      )
      allow(section_cf).to receive(:dig).with('field_options').and_return(section_cf.field_options)

      dummy.instance_variable_set(:@item, double('CatalogItem', id: 1))
      dummy.instance_variable_set(:@custom_fields, [section_cf])
      allow(::ExpressionPlaceholderValidationService).to receive(:call).and_return({ success: true, errors: [] })
      dummy.send(:formserv_fields)

      expect(sec_formula_field.field_options['expr']).to eq('concat({{name}}, {{cf_field}})')
    end

    context 'line 114 - reference conditions for derived lookup/multi-lookup fields' do
      # Covers: overall if ELSE (skip assignment), and reference.present? ELSE
      it 'does not deserialize when reference is nil' do
        cf = double('CustomField',
          lookup_field?: true,
          has_section?: false,
          multi_lookup_field?: false,
          attachment_field?: false,
          formula_field?: false,
          regex_validation_field?: false,
          derived: true,
          field_options: { 'conditions' => '[]' },
          reference: nil
        )

        allow(cf).to receive(:custom_validation_field?).and_return(false)
        dummy.instance_variable_set(:@custom_fields, [cf])
        expect { dummy.send(:formserv_fields) }.not_to raise_error
      end

      # Covers: reference&.dig('field_options').present? ELSE - empty ref, no field_options
      it 'does not deserialize when reference has no field_options' do
        cf = double('CustomField',
          lookup_field?: true,
          has_section?: false,
          multi_lookup_field?: false,
          attachment_field?: false,
          regex_validation_field?: false,
          formula_field?: false,
          derived: true,
          field_options: { 'conditions' => '[]' },
          reference: {}
        )

        allow(cf).to receive(:custom_validation_field?).and_return(false)
        dummy.instance_variable_set(:@custom_fields, [cf])
        dummy.send(:formserv_fields)

        expect(cf.reference['field_options']).to be_nil
      end

      # Covers: cf.lookup_field? THEN (assignment runs, lookup_field? is true)
      it 'deserializes reference conditions for derived lookup field' do
        ref_hash = { 'field_options' => { 'conditions' => '[]' } }
        cf = double('CustomField',
          lookup_field?: true,   # hits lookup_field? THEN
          multi_lookup_field?: false,
          has_section?: false,
          attachment_field?: false,
          regex_validation_field?: false,
          formula_field?: false,
          derived: true,
          field_options: { 'conditions' => '[]' },
          reference: ref_hash
        )

        allow(cf).to receive(:custom_validation_field?).and_return(false)
        dummy.instance_variable_set(:@custom_fields, [cf])
        dummy.send(:formserv_fields)

        expect(ref_hash.dig('field_options', 'conditions')).to eq([])
      end

      # Covers: cf.multi_lookup_field? THEN (assignment runs, multi_lookup true, lookup false)
      it 'deserializes reference conditions for derived multi-lookup field' do
        ref_hash = { 'field_options' => { 'conditions' => '[]' } }
        cf = double('CustomField',
          lookup_field?: false,
          multi_lookup_field?: true,  # hits multi_lookup_field? THEN
          has_section?: false,
          attachment_field?: false,
          regex_validation_field?: false,
          formula_field?: false,
          derived: true,
          field_options: { 'conditions' => '[]' },
          reference: ref_hash
        )

        allow(cf).to receive(:custom_validation_field?).and_return(false)
        dummy.instance_variable_set(:@custom_fields, [cf])
        dummy.send(:formserv_fields)

        expect(ref_hash.dig('field_options', 'conditions')).to eq([])
      end

      # Covers: overall if ELSE - derived false
      it 'does not deserialize when field is not derived' do
        ref_hash = { 'field_options' => { 'conditions' => '[]' } }
        cf = double('CustomField',
          lookup_field?: true,
          has_section?: false,
          multi_lookup_field?: false,
          attachment_field?: false,
          formula_field?: false,
          regex_validation_field?: false,
          derived: false,
          field_options: { 'conditions' => '[]' },
          reference: ref_hash
        )

        allow(cf).to receive(:custom_validation_field?).and_return(false)
        dummy.instance_variable_set(:@custom_fields, [cf])
        dummy.send(:formserv_fields)

        expect(ref_hash.dig('field_options', 'conditions')).to eq('[]')
      end

      # Covers: overall if ELSE - neither lookup nor multi_lookup (e.g. attachment)
      it 'does not deserialize for derived attachment field' do
        ref_hash = { 'field_options' => { 'conditions' => '[]' } }
        cf = double('CustomField',
          lookup_field?: false,
          multi_lookup_field?: false,
          attachment_field?: true,
          has_section?: false,
          formula_field?: false,
          regex_validation_field?: false,
          derived: true,
          field_options: { 'allowed_file_types' => '[]' },
          reference: ref_hash,
          deserialize_file_types: []
        )

        allow(cf).to receive(:custom_validation_field?).and_return(false)
        dummy.instance_variable_set(:@custom_fields, [cf])
        dummy.send(:formserv_fields)

        expect(ref_hash.dig('field_options', 'conditions')).to eq('[]')
      end
    end

    context 'regex validation constraint conversion' do
      let(:category) { create_service_category }
      let(:item) do
        i = create_service_item(category.id)
        field_hash = get_field({ type: :custom_text, label: 'Test Field' })
        field_hash[:field_options] ||= {}
        field_hash[:field_options]['validation_type'] = 'regex'
        field_hash[:field_options]['validation_constraint'] = "regexMatch({{cf_test_field}}, '^[0-9]+$')"
        i.fields = [field_hash]
        i.save!
        i.reload
        i
      end

      it 'converts regex validation constraint for custom fields with regex validation (line 100)' do
        cf = item.fields.first
        dummy.instance_variable_set(:@custom_fields, [cf])
        dummy.send(:formserv_fields)

        expect(cf.field_options['validation_constraint']).to eq('^[0-9]+$')
      end

      it 'converts regex validation constraint for section fields with regex validation (line 106)' do
        section_data = build_dynamic_one_section_data
        section_data[:fields].first[:field_options] ||= {}
        section_data[:fields].first[:field_options]['validation_type'] = 'regex'
        section_data[:fields].first[:field_options]['validation_constraint'] = "regexMatch({{cf_section_field}}, '^[a-z]+$')"

        first_field_hash = item.fields.first.as_json(root: false).deep_symbolize_keys
        item.fields = [first_field_hash, section_data]
        item.save!
        item.reload

        section_cf = item.fields.find(&:has_section?)
        dummy.instance_variable_set(:@item, item)
        dummy.instance_variable_set(:@custom_fields, item.fields)
        allow(::ExpressionPlaceholderValidationService).to receive(:call).and_return({ success: true, errors: [] })
        dummy.send(:formserv_fields)

        sec_field_with_regex = section_cf.fields.find(&:regex_validation_field?)
        expect(sec_field_with_regex.field_options['validation_constraint']).to eq('^[a-z]+$')
      end
    end

    it 'deserializes conditions for lookup field (line 126)' do
      cf = double('CustomField',
        lookup_field?: true,
        regex_validation_field?: false,
        custom_validation_field?: false,
        has_section?: false,
        multi_lookup_field?: false,
        attachment_field?: false,
        formula_field?: false,
        derived: false,
        field_options: { 'conditions' => '{"agent":[],"requester":[]}' }
      )
      dummy.instance_variable_set(:@item, double('CatalogItem', id: 1))
      dummy.instance_variable_set(:@custom_fields, [cf])
      allow(::ExpressionPlaceholderValidationService).to receive(:call).and_return({ success: true, errors: [] })
      dummy.send(:formserv_fields)

      expect(cf.field_options['conditions']).to eq({ 'agent' => [], 'requester' => [] })
    end

    it 'deserializes conditions for derived lookup field reference (line 133)' do
      ref_field_options = { 'conditions' => '{"agent":[],"requester":[]}' }
      reference_hash = { 'field_options' => ref_field_options }
      cf = double('CustomField',
        lookup_field?: true,
        regex_validation_field?: false,
        custom_validation_field?: false,
        has_section?: false,
        multi_lookup_field?: false,
        attachment_field?: false,
        formula_field?: false,
        derived: true,
        reference: reference_hash,
        field_options: { 'conditions' => '{"agent":[],"requester":[]}' }
      )
      dummy.instance_variable_set(:@item, double('CatalogItem', id: 1))
      dummy.instance_variable_set(:@custom_fields, [cf])
      allow(::ExpressionPlaceholderValidationService).to receive(:call).and_return({ success: true, errors: [] })
      dummy.send(:formserv_fields)

      expect(ref_field_options['conditions']).to eq({ 'agent' => [], 'requester' => [] })
    end
  end

  describe '#field_has_invalid_placeholders?' do
    it 'covers line 127: reads expr from field.field_options and returns true when validation fails' do
      field = double('Field', field_options: { 'validation_constraint' => '{{cf_x}} > 0' })
      catalog_item = double('CatalogItem', id: 99)
      allow(::ExpressionPlaceholderValidationService).to receive(:call).with(
        expr: '{{cf_x}} > 0',
        options: hash_including(module_id: 99)
      ).and_return({ success: false, errors: ['Invalid placeholder'] })
      expect(dummy.send(:field_has_invalid_placeholders?, field, catalog_item)).to be(true)
    end

    it 'covers line 127: expr is nil when validation_constraint missing, validate_service_catalog_placeholders returns success' do
      field = double('Field', field_options: {})
      catalog_item = double('CatalogItem', id: 5)
      expect(::ExpressionPlaceholderValidationService).not_to receive(:call)
      expect(dummy.send(:field_has_invalid_placeholders?, field, catalog_item)).to be(false)
    end

    it 'covers line 127: expr is nil when field_options is nil, validate_service_catalog_placeholders returns success' do
      field = double('Field', field_options: nil)
      catalog_item = double('CatalogItem', id: 5)
      expect(::ExpressionPlaceholderValidationService).not_to receive(:call)
      expect(dummy.send(:field_has_invalid_placeholders?, field, catalog_item)).to be(false)
    end

    it 'returns false when validation succeeds (line 132)' do
      field = double('Field', field_options: { 'validation_constraint' => '{{cf_valid}}' })
      catalog_item = double('CatalogItem', id: 1)
      allow(::ExpressionPlaceholderValidationService).to receive(:call).and_return({ success: true, errors: [] })
      expect(dummy.send(:field_has_invalid_placeholders?, field, catalog_item)).to be(false)
    end
  end

  context 'when #formserv_fields collects invalid placeholder field names' do
    it 'appends cf.name to @fields_with_invalid_placeholders when field has invalid placeholders (line 103)' do
      allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(true)
      item = double('CatalogItem', id: 100)
      cf = double('CustomField',
        lookup_field?: false,
        regex_validation_field?: false,
        custom_validation_field?: true,
        has_section?: false,
        multi_lookup_field?: false,
        attachment_field?: false,
        formula_field?: false,
        derived: false,
        name: 'Required Field',
        label: 'Required Field',
        field_options: { 'validation_constraint' => "{{cf_missing}} != ''" }
      )
      dummy.instance_variable_set(:@item, item)
      dummy.instance_variable_set(:@custom_fields, [cf])

      allow(::ExpressionPlaceholderValidationService).to receive(:call).and_return({ success: false, errors: [] })

      dummy.send(:formserv_fields)
      expect(dummy.instance_variable_get(:@fields_with_invalid_placeholders)).to include('Required Field')
    end

    it 'does not append to @fields_with_invalid_placeholders when service_catalog_custom_validation? is disabled' do
      allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(false)
      item = double('CatalogItem', id: 100)
      cf = double('CustomField',
        lookup_field?: false,
        regex_validation_field?: false,
        custom_validation_field?: true,
        has_section?: false,
        multi_lookup_field?: false,
        attachment_field?: false,
        formula_field?: false,
        derived: false,
        name: 'Required Field',
        label: 'Required Field',
        field_options: { 'validation_constraint' => "{{cf_missing}} != ''" }
      )
      dummy.instance_variable_set(:@item, item)
      dummy.instance_variable_set(:@custom_fields, [cf])

      expect(::ExpressionPlaceholderValidationService).not_to receive(:call)

      dummy.send(:formserv_fields)
      expect(dummy.instance_variable_get(:@fields_with_invalid_placeholders)).to eq([])
    end

    it 'appends sec_field.name to @fields_with_invalid_placeholders when section field has custom validation and invalid placeholders (line 110)' do
      allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(true)
      item = double('CatalogItem', id: 100)
      sec_field_options = { 'validation_type' => 'custom', 'validation_constraint' => "{{cf_missing}} != ''" }
      sec_field = double('SectionChildField',
        lookup_field?: false,
        regex_validation_field?: false,
        custom_validation_field?: true,
        multi_lookup_field?: false,
        attachment_field?: false,
        formula_field?: false,
        name: 'cf_sec_custom_val',
        field_options: sec_field_options
      )
      allow(sec_field).to receive(:dig).with('field_options').and_return(sec_field_options)
      allow(sec_field).to receive(:field_options).and_return(sec_field_options)

      section_cf = double('SectionField',
        lookup_field?: false,
        regex_validation_field?: false,
        custom_validation_field?: false,
        has_section?: true,
        multi_lookup_field?: false,
        attachment_field?: false,
        formula_field?: false,
        derived: false,
        reference: nil,
        name: 'section_cf',
        field_options: {},
        fields: [sec_field]
      )
      allow(section_cf).to receive(:dig).with('field_options').and_return(section_cf.field_options)

      dummy.instance_variable_set(:@item, item)
      dummy.instance_variable_set(:@custom_fields, [section_cf])
      allow(::ExpressionPlaceholderValidationService).to receive(:call).and_return({ success: false, errors: [] })

      dummy.send(:formserv_fields)
      expect(dummy.instance_variable_get(:@fields_with_invalid_placeholders)).to include('cf_sec_custom_val')
    end
  end

  describe '#convert_formula_expr_to_liquid' do
    context 'when expression is blank' do
      it 'returns early without modifying field_options (line 144)' do
        field = double('CustomField', field_options: { 'formula' => 'true', 'expr' => '' })
        expect { dummy.send(:convert_formula_expr_to_liquid, field) }.not_to raise_error
        expect(field.field_options['expr']).to eq('')
      end

      it 'returns early when expr key is missing' do
        field = double('CustomField', field_options: { 'formula' => 'true' })
        expect { dummy.send(:convert_formula_expr_to_liquid, field) }.not_to raise_error
      end
    end

    context 'when expression uses string key' do
      it 'converts #{...} to {{...}} format (line 148)' do
        field_options = { 'expr' => 'concat(#{name}, #{cost})' }
        field = double('CustomField', field_options: field_options)

        dummy.send(:convert_formula_expr_to_liquid, field)

        expect(field.field_options['expr']).to eq('concat({{name}}, {{cost}})')
      end
    end

    context 'when expression uses symbol key' do
      it 'converts #{...} to {{...}} format (line 149)' do
        field_options = { expr: 'concat(#{name}, #{cost})' }
        field = double('CustomField', field_options: field_options)

        dummy.send(:convert_formula_expr_to_liquid, field)

        expect(field.field_options[:expr]).to eq('concat({{name}}, {{cost}})')
      end
    end

    context 'when expression has both string and symbol keys' do
      it 'converts both keys using the string key value (lines 148-149)' do
        # Method reads string key first, converts it, and applies to both keys
        field_options = { 'expr' => 'concat(#{name})', expr: 'concat(#{cost})' }
        field = double('CustomField', field_options: field_options)

        dummy.send(:convert_formula_expr_to_liquid, field)

        # Both keys get the converted value from the string key (priority)
        expect(field.field_options['expr']).to eq('concat({{name}})')
        expect(field.field_options[:expr]).to eq('concat({{name}})')
      end
    end
  end
end

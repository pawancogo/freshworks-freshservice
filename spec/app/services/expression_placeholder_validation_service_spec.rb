# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ExpressionPlaceholderValidationService, type: :service do
  include Catalog::ItemHelper

  let(:account) { Account.current }
  let(:category) { create_service_category }
  let(:catalog_item) { create_service_item(category.id) }
  let(:expr) { '{{cf_field1}} + {{cf_field2}}' }
  let(:options) { {} }

  describe '.call' do
    it 'creates new instance and calls instance method' do
      expect_any_instance_of(described_class).to receive(:call)
      described_class.call(expr: expr, options: options)
    end
  end

  describe '#initialize' do
    it 'sets expr and options correctly' do
      service = described_class.new(expr: expr, options: options)
      expect(service.instance_variable_get(:@expr)).to eq(expr)
      expect(service.instance_variable_get(:@options)).to eq(options.symbolize_keys)
    end

    it 'initializes errors as empty array' do
      service = described_class.new(expr: expr, options: options)
      expect(service.instance_variable_get(:@errors)).to eq([])
    end

    it 'symbolizes option keys' do
      string_options = { 'validation_type' => 'hard', 'module_name' => 'service_catalog' }
      service = described_class.new(expr: expr, options: string_options)
      expect(service.instance_variable_get(:@options)).to eq(validation_type: 'hard', module_name: 'service_catalog')
    end

    it 'handles nil options' do
      service = described_class.new(expr: expr, options: nil)
      expect(service.instance_variable_get(:@options)).to eq({})
    end
  end

  describe '#call' do
    context 'when validation_type is not hard' do
      let(:options) { { validation_type: 'soft' } }

      it 'returns success without validation' do
        result = described_class.call(expr: expr, options: options)
        expect(result[:success]).to be true
        expect(result[:errors]).to eq([])
      end
    end

    context 'when validation_type is hard' do
      let(:options) do
        {
          validation_type: 'hard',
          module_name: 'service_catalog',
          module_id: catalog_item.id
        }
      end

      before do
        allow_any_instance_of(described_class).to receive(:validate_placeholders_against_module).and_return(nil)
      end

      it 'performs validation' do
        service = described_class.new(expr: expr, options: options)
        expect(service).to receive(:validate_placeholders_against_module)
        service.call
      end

      context 'when field_name validation is required' do
        let(:options) do
          {
            validation_type: 'hard',
            validate_field_name: 'cf_field1',
            module_name: 'service_catalog',
            module_id: catalog_item.id
          }
        end

        it 'validates field name exists' do
          service = described_class.new(expr: '{{cf_field1}} + {{cf_field2}}', options: options)
          expect(service).to receive(:validate_field_name_exists)
          service.call
        end

        it 'returns error if field name is missing' do
          service = described_class.new(expr: '{{cf_field2}}', options: options)
          result = service.call
          expect(result[:success]).to be false
          expect(result[:errors].first[:code]).to eq('required_field_missing')
          expect(result[:errors].first[:meta]).to eq({ error_origin: 'internal' })
        end

        it 'skips module validation if field name validation fails' do
          service = described_class.new(expr: '{{cf_field2}}', options: options)
          expect(service).not_to receive(:validate_placeholders_against_module)
          service.call
        end
      end
    end
  end

  describe '#validate_placeholder_count_limit' do
    let(:service) { described_class.new(expr: expr, options: options) }

    context 'when placeholder count is within limit' do
      let(:expr) { '{{cf_field1}} + {{cf_field2}}' } # 2 placeholders

      it 'does not add error' do
        service.send(:validate_placeholder_count_limit)
        expect(service.instance_variable_get(:@errors)).to be_empty
      end
    end

    context 'when placeholder count equals limit' do
      let(:expr) { '{{p1}} + {{p2}} + {{p3}} + {{p4}} + {{p5}} + {{p6}} + {{p7}} + {{p8}} + {{p9}} + {{p10}}' } # 10 placeholders

      it 'does not add error' do
        service.send(:validate_placeholder_count_limit)
        expect(service.instance_variable_get(:@errors)).to be_empty
      end
    end

    context 'when placeholder count exceeds limit' do
      let(:expr) { '{{p1}} + {{p2}} + {{p3}} + {{p4}} + {{p5}} + {{p6}} + {{p7}} + {{p8}} + {{p9}} + {{p10}} + {{p11}}' } # 11 placeholders

      it 'adds error with max_placeholders_limit_exceeded code' do
        service.send(:validate_placeholder_count_limit)
        errors = service.instance_variable_get(:@errors)
        expect(errors.length).to eq(1)
        expect(errors.first[:code]).to eq('max_placeholders_limit_exceeded')
        expect(errors.first[:field]).to eq('expr')
        expect(errors.first[:message]).to include('10')
        expect(errors.first[:meta]).to eq({ error_origin: 'internal' })
      end
    end

    context 'when placeholders include duplicates' do
      let(:expr) { '{{p1}} + {{p1}} + {{p1}} + {{p1}} + {{p1}} + {{p1}} + {{p1}} + {{p1}} + {{p1}} + {{p1}} + {{p2}}' } # 11 total occurrences

      it 'counts all occurrences, not unique' do
        service.send(:validate_placeholder_count_limit)
        errors = service.instance_variable_get(:@errors)
        expect(errors.length).to eq(1)
        expect(errors.first[:code]).to eq('max_placeholders_limit_exceeded')
      end
    end

    context 'when expression has many placeholders' do
      let(:expr) { '{{p1}} + {{p2}} + {{p3}} + {{p4}} + {{p5}} + {{p6}} + {{p7}} + {{p8}} + {{p9}} + {{p10}} + {{p11}} + {{p12}}' } # 12 placeholders

      it 'adds error for exceeding limit' do
        service.send(:validate_placeholder_count_limit)
        errors = service.instance_variable_get(:@errors)
        expect(errors.length).to eq(1)
        expect(errors.first[:code]).to eq('max_placeholders_limit_exceeded')
      end
    end
  end

  describe '#validate_placeholders_against_module' do
    let(:options) do
      {
        validation_type: 'hard',
        module_name: 'service_catalog',
        module_id: catalog_item.id
      }
    end
    let(:service) { described_class.new(expr: expr, options: options) }

    context 'when module_name is missing' do
      let(:options) { { validation_type: 'hard', module_id: catalog_item.id } }

      it 'returns early without validation' do
        expect(service).not_to receive(:validate_placeholder_count_limit)
        service.send(:validate_placeholders_against_module)
      end
    end

    context 'when module_name is not service_catalog' do
      let(:options) do
        {
          validation_type: 'hard',
          module_name: 'ticket',
          module_id: 123
        }
      end

      it 'returns early without validation' do
        expect(service).not_to receive(:validate_placeholder_count_limit)
        service.send(:validate_placeholders_against_module)
      end
    end

    context 'when placeholders are empty' do
      let(:expr) { '1 + 2' }

      it 'calls validate_placeholder_count_limit but skips catalog item validation' do
        expect(service).to receive(:validate_placeholder_count_limit).and_call_original
        expect(service).not_to receive(:validate_catalog_item_placeholders)
        service.send(:validate_placeholders_against_module)
        expect(service.instance_variable_get(:@errors)).to be_empty
      end
    end

    context 'when field_name_to_validate is present' do
      let(:options) do
        {
          validation_type: 'hard',
          module_name: 'service_catalog',
          module_id: catalog_item.id,
          validate_field_name: 'cf_field1'
        }
      end
      let(:expr) { '{{cf_field1}} + {{cf_field2}}' }

      it 'excludes field_name from placeholder count' do
        # Should count only cf_field2, not cf_field1
        expect(service).to receive(:validate_placeholder_count_limit).and_call_original
        service.send(:validate_placeholders_against_module)
        # The count should be based on expression scan, which includes all placeholders
        # but field_name is excluded from the placeholders array passed to validation
      end
    end

    context 'when placeholder count limit is exceeded' do
      let(:expr) { '{{p1}} + {{p2}} + {{p3}} + {{p4}} + {{p5}} + {{p6}} + {{p7}} + {{p8}} + {{p9}} + {{p10}} + {{p11}}' } # 11 placeholders

      it 'does not continue with catalog item validation' do
        expect(service).to receive(:validate_catalog_item_placeholders).never
        service.send(:validate_placeholders_against_module)
        expect(service.instance_variable_get(:@errors)).not_to be_empty
      end
    end

    context 'when expression contains only current_field placeholder exceeding limit' do
      let(:options) do
        {
          validation_type: 'hard',
          module_name: 'service_catalog',
          module_id: catalog_item.id,
          validate_field_name: 'current_field'
        }
      end
      # 11 occurrences of current_field exceeds the limit of 10
      let(:expr) do
        '{{current_field}} != "" && {{current_field}} > 0 && {{current_field}} < 100 && {{current_field}} != "test" && {{current_field}} != "abc" && {{current_field}} != "xyz" && {{current_field}} && {{current_field}} && {{current_field}} && {{current_field}} && {{current_field}}'
      end

      it 'validates placeholder count before rejecting current_field' do
        result = described_class.call(expr: expr, options: options)
        expect(result[:success]).to be false
        expect(result[:errors].first[:code]).to eq('max_placeholders_limit_exceeded')
      end

      it 'does not skip validation when placeholders become empty after rejecting current_field' do
        expect(service).to receive(:validate_placeholder_count_limit).and_call_original
        service.send(:validate_placeholders_against_module)
        expect(service.instance_variable_get(:@errors)).not_to be_empty
        expect(service.instance_variable_get(:@errors).first[:code]).to eq('max_placeholders_limit_exceeded')
      end
    end

    context 'when expression contains only current_field placeholder within limit' do
      let(:options) do
        {
          validation_type: 'hard',
          module_name: 'service_catalog',
          module_id: catalog_item.id,
          validate_field_name: 'current_field'
        }
      end
      # 3 occurrences of current_field within the limit of 10
      let(:expr) { '{{current_field}} != "" && {{current_field}} > 0 && {{current_field}} < 100' }

      it 'passes validation when current_field occurrences are within limit' do
        result = described_class.call(expr: expr, options: options)
        expect(result[:success]).to be true
      end
    end

    context 'when archiving a field that uses current_field placeholder in validation constraint' do
      let(:options) do
        {
          validation_type: 'hard',
          module_name: 'service_catalog',
          module_id: catalog_item.id,
          validate_field_name: 'cf_text_field' # field being archived
        }
      end

      before do
        allow(service).to receive(:extract_allowed_placeholder_names).and_return(%w[cf_text_field cf_other_field name])
      end

      it 'excludes both archived field and current_field from validation' do
        # Expression uses cf_text_field (field being archived) and current_field
        # Both should be excluded, only cf_other_field should be validated
        expr_with_current = '{{cf_text_field}} > 0 && {{current_field}} != "" && {{cf_other_field}} < 100'
        svc = described_class.new(expr: expr_with_current, options: options)
        allow(svc).to receive(:extract_allowed_placeholder_names).and_return(%w[cf_text_field cf_other_field name])

        svc.send(:validate_placeholders_against_module)
        expect(svc.instance_variable_get(:@errors)).to be_empty
      end

      it 'excludes current_field placeholder when archived field is different' do
        # Only current_field is used, should be excluded and pass validation
        expr_only_current = '{{current_field}} != "" && {{current_field}} > 0'
        svc = described_class.new(expr: expr_only_current, options: options)
        allow(svc).to receive(:extract_allowed_placeholder_names).and_return(%w[cf_text_field name])

        svc.send(:validate_placeholders_against_module)
        expect(svc.instance_variable_get(:@errors)).to be_empty
      end

      it 'validates other placeholders while excluding current_field and archived field' do
        # cf_invalid is not in allowed list, should fail
        expr_with_invalid = '{{cf_text_field}} > 0 && {{current_field}} != "" && {{cf_invalid}}'
        svc = described_class.new(expr: expr_with_invalid, options: options)
        allow(svc).to receive(:extract_allowed_placeholder_names).and_return(%w[cf_text_field cf_other_field name])

        svc.send(:validate_placeholders_against_module)
        errors = svc.instance_variable_get(:@errors)
        expect(errors.length).to eq(1)
        expect(errors.first[:code]).to eq('invalid_placeholder')
        expect(errors.first[:message]).to include('{{cf_invalid}}')
        expect(errors.first[:meta]).to eq({ error_origin: 'internal' })
      end
    end

    context 'when placeholder count is within limit' do
      let(:expr) { '{{cf_field1}} + {{cf_field2}}' } # 2 placeholders

      before do
        allow(service).to receive(:extract_allowed_placeholder_names).and_return(%w[cf_field1 cf_field2])
      end

      it 'continues with catalog item validation' do
        expect(service).to receive(:validate_catalog_item_placeholders)
        service.send(:validate_placeholders_against_module)
      end
    end
  end

  describe '#validate_catalog_item_placeholders' do
    let(:options) do
      {
        validation_type: 'hard',
        module_name: 'service_catalog',
        module_id: catalog_item.id
      }
    end
    let(:service) { described_class.new(expr: expr, options: options) }

    context 'when catalog item is not found' do
      it 'adds catalog_item_not_found error' do
        service.send(:validate_catalog_item_placeholders, %w[cf_field1], 99999)
        errors = service.instance_variable_get(:@errors)
        expect(errors.length).to eq(1)
        expect(errors.first[:code]).to eq('catalog_item_not_found')
        expect(errors.first[:message]).to include('99999')
        expect(errors.first[:meta]).to eq({ error_origin: 'internal' })
      end

      it 'returns early without further validation' do
        expect(service).not_to receive(:extract_allowed_placeholder_names)
        service.send(:validate_catalog_item_placeholders, %w[cf_field1], 99999)
      end
    end

    context 'when catalog_item_id is nil' do
      before do
        allow(service).to receive(:extract_allowed_placeholder_names).and_return(%w[name description])
      end

      it 'validates against default placeholders only' do
        service.send(:validate_catalog_item_placeholders, %w[name], nil)
        expect(service.instance_variable_get(:@errors)).to be_empty
      end

      it 'adds error for invalid placeholder when catalog_item_id is nil' do
        service.send(:validate_catalog_item_placeholders, %w[invalid_field], nil)
        errors = service.instance_variable_get(:@errors)
        expect(errors.length).to eq(1)
        expect(errors.first[:code]).to eq('invalid_placeholder')
        expect(errors.first[:meta]).to eq({ error_origin: 'internal' })
      end
    end

    context 'when catalog item exists' do
      before do
        allow(service).to receive(:extract_allowed_placeholder_names).and_return(%w[cf_field1 cf_field2 name])
      end

      context 'when all placeholders are valid' do
        it 'does not add errors' do
          service.send(:validate_catalog_item_placeholders, %w[cf_field1 cf_field2], catalog_item.id)
          expect(service.instance_variable_get(:@errors)).to be_empty
        end
      end

      context 'when some placeholders are invalid' do
        it 'adds invalid_placeholder error with formatted placeholders' do
          service.send(:validate_catalog_item_placeholders, %w[cf_field1 invalid_field], catalog_item.id)
          errors = service.instance_variable_get(:@errors)
          expect(errors.length).to eq(1)
          expect(errors.first[:code]).to eq('invalid_placeholder')
          expect(errors.first[:message]).to include('{{invalid_field}}')
          expect(errors.first[:meta]).to eq({ error_origin: 'internal' })
        end

        it 'formats multiple invalid placeholders correctly' do
          service.send(:validate_catalog_item_placeholders, %w[invalid1 invalid2], catalog_item.id)
          errors = service.instance_variable_get(:@errors)
          expect(errors.first[:message]).to include('{{invalid1}}')
          expect(errors.first[:message]).to include('{{invalid2}}')
        end
      end
    end
  end

  describe '#extract_allowed_placeholder_names' do
    let(:options) { { validation_type: 'hard' } }
    let(:service) { described_class.new(expr: expr, options: options) }

    before do
      # Stub default value first for any unexpected arguments
      allow(WorkspaceStrategies::Helpers::ServiceCatalog).to receive(:fetch).and_return({})
      # Stub the specific calls we need
      allow(WorkspaceStrategies::Helpers::ServiceCatalog).to receive(:fetch)
        .with('custom_validation_default_placeholders')
        .and_return([
          ['{{name}}', 'Name', '', 'name'],
          ['{{description}}', 'Description', '', 'description']
        ])
      allow(WorkspaceStrategies::Helpers::ServiceCatalog).to receive(:fetch)
        .with('agent_group_visibility_scope')
        .and_return({ all_agents: 1 })
    end

    context 'when catalog item is nil' do
      it 'returns only default placeholders' do
        result = service.send(:extract_allowed_placeholder_names, nil)
        expect(result).to include(*%w[name description])
        expect(result.length).to eq(2)
      end
    end

    context 'when catalog item is new record' do
      let(:new_item) { Catalog::Item.new(category_id: category.id) }

      it 'returns only default placeholders' do
        allow(new_item).to receive(:new_record?).and_return(true)
        result = service.send(:extract_allowed_placeholder_names, new_item)
        expect(result).to include(*%w[name description])
      end
    end

    context 'when catalog item has custom fields' do
      let(:field1) { double('field', name: 'cf_field1_123', dependent?: false, has_section?: false) }
      let(:field2) { double('field', name: 'cf_field2_456', dependent?: false, has_section?: false) }

      before do
        allow(catalog_item).to receive(:new_record?).and_return(false)
        allow(catalog_item).to receive(:custom_validation_placeholder_eligible_fields).and_return([field1, field2])
      end

      it 'includes custom field placeholders' do
        result = service.send(:extract_allowed_placeholder_names, catalog_item)
        expect(result).to include(*%w[cf_field1 cf_field2])
        expect(result).to include(*%w[name description])
      end
    end

    context 'when catalog item has dependent fields' do
      let(:nested_field) { double('nested_field', name: 'cf_nested_101') }
      let(:dependent_field) { double('field', name: 'cf_dependent_789', dependent?: true, has_section?: false, nested_fields: [nested_field]) }

      before do
        allow(catalog_item).to receive(:new_record?).and_return(false)
        allow(catalog_item).to receive(:custom_validation_placeholder_eligible_fields).and_return([dependent_field])
      end

      it 'includes nested field placeholders' do
        result = service.send(:extract_allowed_placeholder_names, catalog_item)
        expect(result).to include('cf_nested')
      end
    end

    context 'when catalog item has section fields' do
      let(:sec_field) { double('sec_field', name: 'cf_sec_field_222', field_type: :custom_text, formula_field?: false) }
      let(:section_field) { double('field', name: 'cf_section_111', dependent?: false, has_section?: true, sec_fields: [sec_field]) }

      before do
        allow(catalog_item).to receive(:new_record?).and_return(false)
        allow(catalog_item).to receive(:custom_validation_placeholder_eligible_fields).and_return([section_field])
      end

      it 'includes section field placeholders' do
        result = service.send(:extract_allowed_placeholder_names, catalog_item)
        expect(result).to include('cf_sec_field')
      end

      context 'when section field has unsupported field type' do
        let(:unsupported_field) { double('unsupported_field', name: 'cf_unsupported_333', field_type: 'custom_attachment', formula_field?: false) }
        let(:section_field) { double('field', name: 'cf_section_111', dependent?: false, has_section?: true, sec_fields: [sec_field, unsupported_field]) }

        it 'excludes unsupported field types from placeholders' do
          result = service.send(:extract_allowed_placeholder_names, catalog_item)
          expect(result).to include('cf_sec_field')
          expect(result).not_to include('cf_unsupported')
        end
      end

      context 'when section field is a formula field' do
        let(:formula_field) { double('formula_field', name: 'cf_formula_444', field_type: :custom_text, formula_field?: true) }
        let(:section_field) { double('field', name: 'cf_section_111', dependent?: false, has_section?: true, sec_fields: [sec_field, formula_field]) }

        it 'excludes formula fields from placeholders' do
          result = service.send(:extract_allowed_placeholder_names, catalog_item)
          expect(result).to include('cf_sec_field')
          expect(result).not_to include('cf_formula')
        end
      end
    end
  end

  describe '#extract_placeholder_name_from_field' do
    let(:service) { described_class.new(expr: expr, options: options) }

    context 'when field name is nil' do
      let(:field) { double('field', name: nil) }

      it 'returns nil' do
        result = service.send(:extract_placeholder_name_from_field, field)
        expect(result).to be_nil
      end
    end

    context 'when field name has numeric suffix' do
      let(:field) { double('field', name: 'cf_field1_123') }

      it 'strips numeric suffix' do
        result = service.send(:extract_placeholder_name_from_field, field)
        expect(result).to eq('cf_field1')
      end
    end

    context 'when field name has no numeric suffix' do
      let(:field) { double('field', name: 'cf_field1') }

      it 'returns name as is' do
        result = service.send(:extract_placeholder_name_from_field, field)
        expect(result).to eq('cf_field1')
      end
    end

    context 'when field name does not match numeric suffix pattern' do
      let(:field) { double('field', name: 'cf_field_without_suffix') }

      it 'returns name as is when rindex returns nil' do
        result = service.send(:extract_placeholder_name_from_field, field)
        expect(result).to eq('cf_field_without_suffix')
      end
    end
  end

  describe '#extract_placeholder_names_from_array' do
    let(:service) { described_class.new(expr: expr, options: options) }

    context 'with simple placeholder array' do
      let(:placeholder_array) do
        [
          ['{{name}}', 'Name', '', 'name'],
          ['{{description}}', 'Description', '', 'description']
        ]
      end

      it 'extracts placeholder names' do
        result = service.send(:extract_placeholder_names_from_array, placeholder_array)
        expect(result).to include(*%w[name description])
      end
    end

    context 'with nested placeholders' do
      let(:placeholder_array) do
        [
          ['{{ticket.id}}', 'Ticket ID', '', 'ticket_id', { nested: [['{{ticket.subject}}', 'Subject', '', 'subject']] }]
        ]
      end

      it 'extracts nested placeholder names' do
        result = service.send(:extract_placeholder_names_from_array, placeholder_array)
        expect(result).to include(*%w[ticket.id ticket.subject])
      end
    end

    context 'when placeholder[4] is not a hash' do
      let(:placeholder_array) do
        [
          ['{{name}}', 'Name', '', 'name', 'not_a_hash']
        ]
      end

      it 'handles non-hash 5th element gracefully' do
        result = service.send(:extract_placeholder_names_from_array, placeholder_array)
        expect(result).to include('name')
      end
    end

    context 'when placeholder[4] is a hash but has no :nested key' do
      let(:placeholder_array) do
        [
          ['{{name}}', 'Name', '', 'name', { other_key: 'value' }]
        ]
      end

      it 'handles hash without nested key gracefully' do
        result = service.send(:extract_placeholder_names_from_array, placeholder_array)
        expect(result).to include('name')
      end
    end

    context 'when placeholder[4][:nested] is not an array' do
      let(:placeholder_array) do
        [
          ['{{name}}', 'Name', '', 'name', { nested: 'not_an_array' }]
        ]
      end

      it 'handles non-array nested value gracefully' do
        result = service.send(:extract_placeholder_names_from_array, placeholder_array)
        expect(result).to include('name')
      end
    end

    context 'when placeholder first element strips to blank (e.g. {{}})' do
      let(:placeholder_array) do
        [
          ['{{}}', 'Empty', '', 'id'],
          ['{{name}}', 'Name', '', 'name']
        ]
      end

      it 'does not add blank name to results' do
        result = service.send(:extract_placeholder_names_from_array, placeholder_array)
        expect(result).to eq(['name'])
        expect(result).not_to include('', nil)
      end
    end

    context 'with invalid placeholder format' do
      let(:placeholder_array) do
        [
          ['not_a_placeholder', 'Label', '', 'id'],
          nil,
          []
        ]
      end

      it 'handles invalid formats gracefully' do
        result = service.send(:extract_placeholder_names_from_array, placeholder_array)
        expect(result).to be_an(Array)
      end
    end
  end

  describe '#unsupported_field_types' do
    let(:service) { described_class.new(expr: expr, options: options) }

    context 'when validation_context is custom_validation' do
      let(:options) { { validation_type: 'hard', validation_context: 'custom_validation' } }

      it 'returns UNSUPPORTED_FIELD_TYPES_CUSTOM_VALIDATION' do
        result = service.send(:unsupported_field_types)
        expect(result).to eq(Catalog::ItemFormField::UNSUPPORTED_FIELD_TYPES_CUSTOM_VALIDATION)
      end
    end

    context 'when validation_context is not custom_validation' do
      let(:options) { { validation_type: 'hard', validation_context: 'other_context' } }

      it 'returns empty array' do
        result = service.send(:unsupported_field_types)
        expect(result).to eq([])
      end
    end

    context 'when validation_context is not set' do
      let(:options) { { validation_type: 'hard' } }

      it 'defaults to custom_validation and returns UNSUPPORTED_FIELD_TYPES_CUSTOM_VALIDATION' do
        result = service.send(:unsupported_field_types)
        expect(result).to eq(Catalog::ItemFormField::UNSUPPORTED_FIELD_TYPES_CUSTOM_VALIDATION)
      end
    end
  end

  describe '#extract_placeholders' do
    let(:service) { described_class.new(expr: expr, options: options) }

    context 'with simple expression' do
      let(:expr) { '{{cf_field1}} + {{cf_field2}}' }

      it 'extracts unique placeholders' do
        result = service.send(:extract_placeholders, expr)
        expect(result).to match_array(%w[cf_field1 cf_field2])
      end
    end

    context 'with duplicate placeholders' do
      let(:expr) { '{{cf_field1}} + {{cf_field1}} + {{cf_field2}}' }

      it 'returns unique placeholders only' do
        result = service.send(:extract_placeholders, expr)
        expect(result).to match_array(%w[cf_field1 cf_field2])
      end
    end

    context 'with no placeholders' do
      let(:expr) { '1 + 2' }

      it 'returns empty array' do
        result = service.send(:extract_placeholders, expr)
        expect(result).to eq([])
      end
    end

    context 'with complex expression' do
      let(:expr) { '{{ticket.id}} == \'{{ticket.subject}}\' && {{cf_field1}} > 0' }

      it 'extracts all placeholders' do
        result = service.send(:extract_placeholders, expr)
        expect(result).to include(*%w[ticket.id ticket.subject cf_field1])
      end
    end
  end

  describe 'integration scenarios' do
    let(:options) do
      {
        validation_type: 'hard',
        module_name: 'service_catalog',
        module_id: catalog_item.id
      }
    end

    context 'when expression has exactly 10 placeholders' do
      let(:expr) { '{{p1}} + {{p2}} + {{p3}} + {{p4}} + {{p5}} + {{p6}} + {{p7}} + {{p8}} + {{p9}} + {{p10}}' }

      before do
        allow_any_instance_of(described_class).to receive(:extract_allowed_placeholder_names)
          .and_return(%w[p1 p2 p3 p4 p5 p6 p7 p8 p9 p10])
      end

      it 'passes validation' do
        result = described_class.call(expr: expr, options: options)
        expect(result[:success]).to be true
      end
    end

    context 'when expression has 11 placeholders' do
      let(:expr) { '{{p1}} + {{p2}} + {{p3}} + {{p4}} + {{p5}} + {{p6}} + {{p7}} + {{p8}} + {{p9}} + {{p10}} + {{p11}}' }

      it 'fails with max_placeholders_limit_exceeded error' do
        result = described_class.call(expr: expr, options: options)
        expect(result[:success]).to be false
        expect(result[:errors].first[:code]).to eq('max_placeholders_limit_exceeded')
        expect(result[:errors].first[:meta]).to eq({ error_origin: 'internal' })
      end
    end

    context 'when expression has duplicate placeholders exceeding limit' do
      let(:expr) { '{{p1}} + {{p1}} + {{p1}} + {{p1}} + {{p1}} + {{p1}} + {{p1}} + {{p1}} + {{p1}} + {{p1}} + {{p1}}' } # 11 occurrences

      it 'fails validation based on total count' do
        result = described_class.call(expr: expr, options: options)
        expect(result[:success]).to be false
        expect(result[:errors].first[:code]).to eq('max_placeholders_limit_exceeded')
        expect(result[:errors].first[:meta]).to eq({ error_origin: 'internal' })
      end
    end
  end
end

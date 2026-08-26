# frozen_string_literal: true
require 'spec_helper'
RSpec.describe Catalog::CustomFieldHelper, type: :model do
  subject(:helper) { helper_class.new }

  let(:helper_class) do
    Class.new do
      include Catalog::CustomFieldHelper

      # expose private methods for testing by defining public proxies
      public :section_field?, :field_invalid?, :trim_account_id_suffix, :invalid_custom_validation_placeholders?

      # stubs for error handling path
      def handle_item_errors(_code); end
      def pre_population_validator(_field)
        Struct.new(:valid?, :error).new(true, nil)
      end
      def creating_field_with_invalid_type?(_field); false; end
      def field_feature_unsupported?(_field); false; end

      # Stubs for field type checking methods (available from ItemApiMethods in real usage)
      def content_field?(field)
        field['type'] == Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text]
      end

      def rich_text_field?(field)
        field['type'] == Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_rich_text]
      end

      # Stub for RTE fields feature support check
      def rich_text_field_supported?
        true # Default stub, can be overridden in tests
      end

      # Stubs for formula field reference checking (available from FormService::Formula::Utils)
      def field_being_archived?(field)
        field.dig('field_options', 'archived') == 'true'
      end

      def field_being_deleted?(field)
        field['deleted'] == true || field[:deleted] == true
      end

      def field_referenced_in_formula?(field)
        false # Default stub, can be overridden in tests
      end
    end
  end

  describe '#field_invalid? (line 28 - custom validation invalid placeholders)' do
    before do
      allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(true)
      allow(helper).to receive(:field_validation_enabled?).and_return(true)
    end

    it 'returns true when field is being updated with custom validation and invalid placeholders' do
      field = {
        'id' => 'fld_1',
        'name' => 'cf_text_1',
        'label' => 'Text Field',
        'type' => Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
        'field_options' => {
          'validation_constraint' => "{{cf_other}} != ''",
          'validation_type' => 'custom'
        }
      }
      helper.instance_variable_set(:@modified_field_ids, [])
      helper.instance_variable_set(:@item, double('Item', id: 1))

      allow(helper).to receive(:form_update?).and_return(true)
      allow(helper).to receive(:field_validation_enabled?).with(field).and_return(true)
      allow(helper).to receive(:invalid_custom_validation_placeholders?).with(field).and_return(true)

      expect(helper.field_invalid?(field)).to be(true)
    end
  end

  describe '#section_field?' do
    it 'returns true when fields present and isSection is true' do
      field = { 'fields' => [{}], 'field_options' => { 'isSection' => 'true' } }
      expect(helper.section_field?(field)).to be(true)
    end

    it 'returns false when fields empty' do
      field = { 'fields' => [], 'field_options' => { 'isSection' => 'true' } }
      expect(helper.section_field?(field)).to be(false)
    end

    it 'returns false when isSection is false' do
      field = { 'fields' => [{}], 'field_options' => { 'isSection' => 'false' } }
      expect(helper.section_field?(field)).to be(false)
    end
  end

  describe '#field_invalid?' do
    before do
      allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(true)
      allow(helper).to receive(:field_validation_enabled?).and_return(true)
    end

    it 'returns true and invokes error handler when max attachment limit invalid' do
      attachment_type = Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment]
      field = { 'type' => attachment_type, 'field_options' => { 'max_attachment_limit' => (Catalog::ItemConstants::ATTACHMENT_LIMIT_MAX + 1).to_s } }
      allow(helper).to receive(:form_update?).and_return(false)
      expect(helper).to receive(:handle_item_errors).with(:invalid_max_attachment_limit)
      expect(helper.field_invalid?(field)).to be(true)
    end

    it 'returns true and invokes error handler when allowed_file_types is not a subset of account whitelist' do
      attachment_type = Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment]
      allow(Account).to receive(:current).and_return(double('Account', whitelisted_attachment_extensions?: true, whitelisted_attachment_extensions: ['.pdf']))
      allow(helper).to receive(:form_update?).and_return(false)
      field = { 'type' => attachment_type, 'label' => 'Attachments', 'field_options' => { 'allowed_file_types' => ['.pdf', '.exe'].to_json, 'max_attachment_limit' => Catalog::ItemConstants::ATTACHMENT_LIMIT_MIN.to_s } }
      expect(helper).to receive(:handle_item_errors).with({
        type: :attachment_field_invalid_file_types,
        params: { field_label: 'Attachments' }
      })
      allow(helper).to receive(:form_update?).and_return(false)
      expect(helper.field_invalid?(field)).to be(true)
    end

    context 'when an attachment field is being deleted from the item (deleted: true)' do
      let(:attachment_type) { Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment] }

      it 'does not run max attachment limit or allowed file type validation' do
        allow(helper).to receive(:private_api?).and_return(false)
        allow(Account).to receive(:current).and_return(
          double('Account', whitelisted_attachment_extensions?: true, whitelisted_attachment_extensions: ['.pdf'],
                            service_catalog_custom_validation?: false)
        )
        allow(helper).to receive(:form_update?).and_return(false)
        field = {
          'type' => attachment_type,
          'deleted' => true,
          'label' => 'Attachments',
          'field_options' => {
            'max_attachment_limit' => (Catalog::ItemConstants::ATTACHMENT_LIMIT_MAX + 1).to_s,
            'allowed_file_types' => ['.pdf', '.exe'].to_json
          }
        }
        expect(helper).not_to receive(:handle_item_errors).with(:invalid_max_attachment_limit)
        expect(helper).not_to receive(:handle_item_errors).with(
          hash_including(type: :attachment_field_invalid_file_types)
        )
        expect(helper.field_invalid?(field)).to be(false)
      end
    end

    it "returns true for archived and modified field (hits the 'return true' path)" do
      field_id = 'fld_123'
      field = {
        'id' => field_id,
        'type' => Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
        'field_options' => { 'archived' => true }
      }

      # Ensure other validations do not short-circuit
      allow(helper).to receive(:invalid_max_attachment_limit?).and_return(false)

      # Set internal state required by modified_archived_field?
      helper.instance_variable_set(:@modified_field_ids, [{ id: field_id }])
      existing_field = double('ExistingField', archived?: true)
      item_double = double('Item', errors: ActiveModel::Errors.new(double))
      allow(item_double).to receive(:find_field_by).with(:id, field_id).and_return(existing_field)
      helper.instance_variable_set(:@item, item_double)

      expect(helper).to receive(:handle_item_errors).with(:modified_archived_field)
      expect(helper.field_invalid?(field)).to be(true)
    end

    it 'returns false when all validations pass' do
      field = { 'type' => Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], 'field_options' => {} }
      allow(helper).to receive(:form_update?).and_return(false)
      expect(helper.field_invalid?(field)).to be(false)
    end

    it 'returns true when custom validation is invalid (covers line 71 then branch)' do
      field = {
        'type' => Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
        'label' => 'Test Field',
        'field_options' => { 'validation_constraint' => 'invalid expr', 'validation_type' => 'custom' }
      }
      allow(helper).to receive(:form_update?).and_return(false)
      helper.instance_variable_set(:@modified_field_ids, [])
      helper.instance_variable_set(:@item, double('Item', errors: ActiveModel::Errors.new(double)))
      helper.instance_variable_set(:@custom_validation_field_reference_hash, {})

      validator_double = double('Validator', valid?: false, error: { type: :invalid_placeholder })
      allow(Catalog::CustomValidationFieldValidator).to receive(:new).with(field).and_return(validator_double)

      expect(helper).to receive(:handle_item_errors).with({ type: :invalid_placeholder })
      result = helper.field_invalid?(field)
      expect(result).to be(true)
    end

    context 'when field is being archived/deleted and referenced in formula' do
      let(:text_field) do
        {
          'id' => 'field_123',
          'name' => 'cf_text_field_1',
          'label' => 'Test Text Field',
          'type' => Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
          'field_options' => {}
        }
      end

      before do
        # Set up required instance variables to avoid modified_archived_field? check
        helper.instance_variable_set(:@modified_field_ids, [])
        helper.instance_variable_set(:@item, double('item', errors: ActiveModel::Errors.new(double)))

        # Stub the helper methods to trigger our target condition
        allow(helper).to receive(:field_being_archived?).and_return(true)
        allow(helper).to receive(:field_being_deleted?).and_return(false)
        allow(helper).to receive(:field_referenced_in_formula?).and_return(true)

        # Mock formula_operand_supported_field_type? to return true
        allow(helper).to receive(:formula_operand_supported_field_type?).and_return(true)
      end

      it 'returns true and handles field_referenced_in_formula error (covers lines 30-35)' do
        expect(helper).to receive(:handle_item_errors).with({
          type: :field_referenced_in_formula,
          params: { field_name: text_field['label'] }
        })
        expect(helper.field_invalid?(text_field)).to be(true)
      end

      it 'covers line 30 (field_referenced_in_formula? true branch)' do
        # Ensure field_referenced_in_formula? is called and returns true
        expect(helper).to receive(:field_referenced_in_formula?).with(text_field).and_return(true)
        expect(helper).to receive(:handle_item_errors)
        helper.field_invalid?(text_field)
      end

      it 'covers line 31-34 (handle_item_errors call)' do
        # Verify the error handler is called with correct params
        expect(helper).to receive(:handle_item_errors).with(hash_including(
          type: :field_referenced_in_formula,
          params: { field_name: text_field['label'] }
        ))
        helper.field_invalid?(text_field)
      end

      it 'covers line 35 (return true)' do
        # Verify method returns true after handling error
        allow(helper).to receive(:handle_item_errors)
        result = helper.field_invalid?(text_field)
        expect(result).to be(true)
      end
    end

    context 'when field being deleted and referenced in formula' do
      let(:text_field) do
        {
          'id' => 'field_456',
          'name' => 'cf_text_field_1',
          'label' => 'Test Text Field',
          'type' => Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
          'deleted' => true,
          'field_options' => {}
        }
      end

      before do
        # Set up required instance variables
        helper.instance_variable_set(:@modified_field_ids, [])
        helper.instance_variable_set(:@item, double('item'))

        allow(helper).to receive(:field_being_archived?).and_return(false)
        allow(helper).to receive(:field_being_deleted?).and_return(true)
        allow(helper).to receive(:field_referenced_in_formula?).and_return(true)
        allow(helper).to receive(:formula_operand_supported_field_type?).and_return(true)
      end

      it 'returns true for deleted field referenced in formula' do
        expect(helper).to receive(:handle_item_errors).with({
          type: :field_referenced_in_formula,
          params: { field_name: text_field['label'] }
        })
        expect(helper.field_invalid?(text_field)).to be(true)
      end
    end

    context 'when field is being archived/deleted and referenced in custom validation' do
      let(:field_being_archived) { true }
      let(:field_being_deleted) { false }
      let(:field_options) { { 'archived' => 'true' } }
      let(:text_field) do
        {
          'id' => 'field_789',
          'name' => 'cf_text_2_1',
          'label' => 'Field 2',
          'type' => Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
          'field_options' => field_options
        }
      end

      before do
        helper.instance_variable_set(:@modified_field_ids, [])
        helper.instance_variable_set(:@item, double('item', errors: ActiveModel::Errors.new(double)))
        helper.instance_variable_set(:@custom_validation_field_reference_hash, { 'Field 1' => ['cf_text_2'] })
        allow(helper).to receive(:field_being_archived?).and_return(field_being_archived)
        allow(helper).to receive(:field_being_deleted?).and_return(field_being_deleted)
        allow(helper).to receive(:field_referenced_in_formula?).and_return(false)
        allow(helper).to receive(:validate_field_reference_in_formula?).and_return(false)
      end

      it 'returns true and handles validation_constraint_references_fields when field is not derived' do
        expect(helper).to receive(:handle_item_errors).with(hash_including(
          type: :validation_constraint_references_fields,
          params: hash_including(deleted_field_name: 'Field 2')
        ))
        expect(helper.field_invalid?(text_field)).to be(true)
      end

      context 'when field is derived' do
        let(:text_field) do
          super().merge('derived' => true)
        end

        it 'does not run validation_constraint_references check (allows archive/delete)' do
          expect(helper).not_to receive(:handle_item_errors).with(hash_including(type: :validation_constraint_references_fields))
          allow(helper).to receive(:invalid_max_attachment_limit?).and_return(false)
          allow(helper).to receive(:get_invalid_file_types).and_return([])
          helper.field_invalid?(text_field)
        end
      end
    end
  end

  context 'when service_catalog_custom_validation is disabled' do
    before do
      allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(false)
    end

    describe '#process_custom_validations_for_field' do
      let(:field) do
        {
          'type' => Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
          'label' => 'Test Field',
          'field_options' => { 'validation_constraint' => 'invalid', 'validation_type' => 'custom' }
        }
      end

      it 'returns false without running deletion / placeholder / rule checks' do
        helper.instance_variable_set(:@modified_field_ids, [])
        helper.instance_variable_set(:@item, double('Item', id: 1))
        helper.instance_variable_set(:@custom_validation_field_reference_hash, { 'Other' => ['cf_x'] })

        expect(helper).not_to receive(:handle_field_deletion_with_custom_validation)
        expect(helper).not_to receive(:invalid_custom_validation_placeholders?)
        expect(helper).not_to receive(:custom_validation_field_invalid?)
        expect(helper.send(:process_custom_validations_for_field, field)).to be(false)
      end
    end
  end

  describe '#formula_operand_supported_field_type?' do

    before do
      allow(helper).to receive(:private_api?).and_return(true)
    end

    it 'returns true for regular field types (text, dropdown, etc.)' do
      # Text field type code
      text_type_code = Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text]
      field = { 'type' => text_type_code, 'field_options' => {} }
      expect(helper.send(:formula_operand_supported_field_type?, field)).to be(true)
    end

    it 'returns true for dropdown fields (now supported as operands)' do
      # Dropdown field type code (now supported - we use field values)
      dropdown_type_code = Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown]
      field = { 'type' => dropdown_type_code, 'field_options' => {} }
      expect(helper.send(:formula_operand_supported_field_type?, field)).to be(true)
    end

    it 'returns false for formula fields' do
      formula_type_code = Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text]
      field = { 'type' => formula_type_code, 'field_options' => { 'formula' => 'true' } }
      expect(helper.send(:formula_operand_supported_field_type?, field)).to be(false)
    end

    it 'returns false for content fields (static rich text)' do
      content_type_code = Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text]
      field = { 'type' => content_type_code, 'field_options' => {} }
      expect(helper.send(:formula_operand_supported_field_type?, field)).to be(false)
    end

    it 'returns false for rich text fields' do
      rich_text_type_code = Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_rich_text]
      field = { 'type' => rich_text_type_code, 'field_options' => {} }
      expect(helper.send(:formula_operand_supported_field_type?, field)).to be(false)
    end

    it 'returns false for attachment fields' do
      attachment_type_code = Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment]
      field = { 'type' => attachment_type_code, 'field_options' => {} }
      expect(helper.send(:formula_operand_supported_field_type?, field)).to be(false)
    end

    it 'returns true for multi-select dropdown fields (converted to comma-separated strings)' do
      multi_select_type_code = Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_select_dropdown]
      field = { 'type' => multi_select_type_code, 'field_options' => {} }
      expect(helper.send(:formula_operand_supported_field_type?, field)).to be(true)
    end
  end

  describe '#custom_validation_field_invalid?' do
    let(:field) do
      {
        'type' => Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
        'label' => 'Test Field',
        'field_options' => {
          'validation_constraint' => '> 0',
          'validation_error_message' => 'Must be greater than 0',
          'validation_type' => 'custom'
        }
      }
    end

    context 'when validator returns valid' do
      before do
        validator_double = double('Validator', valid?: true, error: nil)
        allow(Catalog::CustomValidationFieldValidator).to receive(:new).with(field).and_return(validator_double)
      end

      it 'returns nil (does not short-circuit)' do
        result = helper.send(:custom_validation_field_invalid?, field)
        expect(result).to be_nil
      end

      it 'does not call handle_item_errors' do
        expect(helper).not_to receive(:handle_item_errors)
        helper.send(:custom_validation_field_invalid?, field)
      end
    end

    context 'when validator returns invalid' do
      let(:error_hash) do
        {
          type: :validation_error_message_length_exceeded,
          params: { field_label: 'Test Field' }
        }
      end

      before do
        validator_double = double('Validator', valid?: false, error: error_hash)
        allow(Catalog::CustomValidationFieldValidator).to receive(:new).with(field).and_return(validator_double)
      end

      it 'calls handle_item_errors with validator error' do
        expect(helper).to receive(:handle_item_errors).with(error_hash)
        helper.send(:custom_validation_field_invalid?, field)
      end

      it 'returns true' do
        allow(helper).to receive(:handle_item_errors)
        result = helper.send(:custom_validation_field_invalid?, field)
        expect(result).to be true
      end
    end
  end

  describe '#trim_account_id_suffix' do
    context 'when field name does not end with account_id suffix' do
      it 'returns the full field name unchanged' do
        result = helper.trim_account_id_suffix('cf_test_field')
        expect(result).to eq('cf_test_field')
      end
    end

    context 'when field name ends with account_id suffix (line 144)' do
      it 'returns the field name with suffix chomped' do
        suffix = "_#{Account.current.id}"
        result = helper.trim_account_id_suffix("cf_test_field#{suffix}")
        expect(result).to eq('cf_test_field')
      end
    end
  end

  describe '#invalid_custom_validation_placeholders?' do
    let(:field) do
      {
        'name' => 'cf_text_field_123',
        'label' => 'Text Field',
        'type' => Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
        'field_options' => {
          'validation_constraint' => '{{current_field}} > {{other_field}}',
          'validation_error_message' => 'Invalid placeholders',
          'validation_type' => 'custom'
        }
      }
    end

    let(:item_double) { double('Item', id: 123) }

    before do
      helper.instance_variable_set(:@item, item_double)
    end

    context 'when validation_type is regex (line 158)' do
      it 'returns false without calling the validation service' do
        regex_field = field.merge('field_options' => field['field_options'].merge('validation_type' => 'regex'))
        expect(::ExpressionPlaceholderValidationService).not_to receive(:call)
        expect(helper).not_to receive(:handle_item_errors)
        expect(helper.invalid_custom_validation_placeholders?(regex_field)).to be(false)
      end
    end

    context 'when validation service returns success (lines 160, 161, 166)' do
      before do
        allow(::ExpressionPlaceholderValidationService).to receive(:call).and_return({ success: true, errors: [] })
      end

      it 'returns false for field with valid placeholders' do
        expect(helper).not_to receive(:handle_item_errors)
        expect(helper.invalid_custom_validation_placeholders?(field)).to be(false)
      end
    end

    context 'when validation service returns failure with invalid placeholders (lines 168, 172)' do
      let(:error_response) do
        {
          success: false,
          errors: [
            {
              field: 'expr',
              message: 'Invalid or missing placeholders in the expression: {{deleted_field}}, {{archived_field}}',
              code: 'invalid_placeholder'
            }
          ]
        }
      end

      before do
        allow(::ExpressionPlaceholderValidationService).to receive(:call).and_return(error_response)
      end

      it 'returns true' do
        expect(helper).to receive(:handle_item_errors).with({
          type: :custom_validation_invalid_placeholders,
          params: { field_name: 'Text Field' }
        })
        expect(helper.invalid_custom_validation_placeholders?(field)).to be(true)
      end

      it 'passes validate_field_name as current_field when field action is create (line 164)' do
        field_with_create = field.merge('action' => 'create')
        expect(::ExpressionPlaceholderValidationService).to receive(:call).with(
          expr: '{{current_field}} > {{other_field}}',
          options: hash_including(validate_field_name: ExpressionPlaceholderValidationService::CURRENT_FIELD_PLACEHOLDER)
        ).and_return(error_response)
        expect(helper.invalid_custom_validation_placeholders?(field_with_create)).to be(true)
      end

      it 'passes validate_field_name as trim_account_id_suffix(field["name"]) when field action is not create (line 164)' do
        allow(helper).to receive(:trim_account_id_suffix).with('cf_text_field_123').and_return('cf_text_field')
        expect(::ExpressionPlaceholderValidationService).to receive(:call).with(
          expr: '{{current_field}} > {{other_field}}',
          options: hash_including(validate_field_name: 'cf_text_field')
        ).and_return(error_response)
        expect(helper.invalid_custom_validation_placeholders?(field)).to be(true)
      end
    end
  end
end

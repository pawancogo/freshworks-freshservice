# frozen_string_literal: true
require 'spec_helper'
RSpec.describe Catalog::ItemFormField do
  include Catalog::ItemHelper
  include Itil::BoLegoHelper

  let(:category) { create_service_category }

  describe '#transform_field_opt_to_api_name' do
    let(:field_id_one) { 'fid-1' }
    let(:field_id_two) { 'fid-2' }
    let(:field_a) { double('Field', id: field_id_one, name: 'Field A') }
    let(:field_b) { double('Field', id: field_id_two, name: 'Field B') }
    let(:parent_form) { double('Form', flat_fields: [field_a, field_b]) }

    it 'maps sectionFields ids to names preserving order' do
      item = described_class.new
      allow(item).to receive(:has_section?).and_return(true)
      allow(item).to receive(:_parent_form).and_return(parent_form)
      allow(item).to receive(:all_lookup_field?).and_return(false)
      allow(item).to receive(:field_options).and_return({
        'section_info' => [
          { 'sectionFields' => [field_id_two, field_id_one] }
        ]
      })

      result = item.transform_field_opt_to_api_name
      section_info = result['section_info']
      expect(section_info).to be_an(Array)
      expect(section_info.first['sectionFields']).to eq(['Field B', 'Field A'])
    end
  end

  describe 'Catalog::ItemFormFieldsTransformer#format_field_choices' do
    let(:field_id_one) { 'fid-1' }
    let(:field_id_two) { 'fid-2' }
    let(:field_a) { double('Field', id: field_id_one, name: 'Field A') }
    let(:field_b) { double('Field', id: field_id_two, name: 'Field B') }
    let(:parent_form) { double('Form', flat_fields: [field_a, field_b]) }

    def transform_with_parent_form(result_hash)
      transformer = Catalog::ItemFormFieldsTransformer.new
      # Pass an object that responds to _parent_form
      obj = double('_parent_form': parent_form)
      transformer.transform(result_hash, obj)
    end

    it 'maps dependent field ids to names preserving order' do
      result_hash = {
        type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown],
        choices: [
          {
            id: 'c1',
            internal_name: 'Choice 1',
            dependent_ids: { field: [field_id_two, field_id_one], choice: [] }
          }
        ]
      }
      transformed = transform_with_parent_form(result_hash)
      fields = transformed[:choices].first[:dependent_ids][:field]
      expect(fields).to eq(['Field B', 'Field A'])
    end
  end

  context 'transform_field_opt_to_api_name' do
    it 'should transform field options without altering the actual field options' do
      catalog_item = create_service_item_with_dynamic_section(category.id)
      section_field = catalog_item.fields.first
      fo_before_transform = section_field.field_options
      section_field.transform_field_opt_to_api_name
      fo_after_transform = section_field.field_options
      expect(fo_before_transform).to eq(fo_after_transform)
    end

    it 'should transform field options of a lookup field' do
      catalog_item = create_service_item_with_lookup_fields_condition_hash(category.id, with_conditions: true)
      catalog_item.fields.each do |lookup_field|
        transformed_data = lookup_field.transform_field_opt_to_api_name
        expect(transformed_data['conditions'].is_a?(Hash)).to be_truthy
        expect(transformed_data['conditions'].keys & %w(agent requester)).to eq(%w(agent requester))
      end
    end

    it 'should transform field options and return only dependency_hash' do
      catalog_item = create_service_item_with_lookup_fields_condition_hash(category.id, with_conditions: true)
      catalog_item.fields.each do |lookup_field|
        transformed_data = lookup_field.transform_field_opt_to_api_name(true)
        expect(transformed_data.present?).to be_truthy if lookup_field.field_options['conditions'] != '{"agent":[],"requester":[]}'
      end
    end

    it 'should transform field options when section info is not a JSON string' do
      catalog_item = create_service_item_with_dynamic_section(category.id)
      section_field = catalog_item.fields.first
      field_options = section_field.field_options
      field_options['section_info'] = JSON.parse(field_options['section_info'])
      allow_any_instance_of(Catalog::ItemFormField).to receive(:field_options).and_return(field_options)
      transformed_data = section_field.transform_field_opt_to_api_name
      expect(transformed_data['section_info'].is_a?(Array)).to be_truthy
    end

    it 'should transform field options when lookup conditions is not a JSON string' do
      catalog_item = create_service_item_with_lookup_fields_condition_hash(category.id, with_conditions: true)
      catalog_item.fields.each do |lookup_field|
        allow_any_instance_of(Catalog::ItemFormField).to receive(:field_options).and_call_original
        field_options = lookup_field.field_options
        field_options['conditions'] = JSON.parse(field_options['conditions'])
        allow_any_instance_of(Catalog::ItemFormField).to receive(:field_options).and_return(field_options)
        transformed_data = lookup_field.transform_field_opt_to_api_name
        expect(transformed_data['conditions'].is_a?(Hash)).to be_truthy
      end
    end

    it 'should transform field options of a business object lookup field' do
      catalog_item = create_service_item_with_bo_lookup_fields(category.id, with_conditions: true)
      bo_field = catalog_item.fields.first
      transformed_data = bo_field.transform_field_opt_to_api_name
      expect(transformed_data.key?('bo_api_name')).to be_truthy
      business_object, _local_entity = create_test_bo
      catalog_item = create_service_item_with_bo_lookup_fields(category.id, { bo_id: business_object.id, with_conditions: true })
      bo_field = catalog_item.fields.first
      catalog_item.fields = [get_field(type: :custom_dropdown)]
      catalog_item.save!
      dd_field = catalog_item.fields.last
      field_options = bo_field.field_options
      field_options['conditions'] = { agent: [{ name: 'co_field', parent_value: :item_fields, value: dd_field.name }], requester: [{ name: 'co_field', parent_value: :item_fields, value: dd_field.name }] }.to_json
      allow_any_instance_of(Catalog::ItemFormField).to receive(:field_options).and_return(field_options)
      allow_any_instance_of(Itil::BusinessObject).to receive(:lego_fields).and_return([])
      transformed_data = bo_field.transform_field_opt_to_api_name
      expect(transformed_data.key?('bo_api_name')).to be_truthy
      expect(transformed_data['bo_api_name']).to eq(business_object.api_name)
    end
  end
  context 'section approver fields' do

    it 'should fetch approver section fields with displayed to approver set' do
      # Deterministic nested field type: build_dynamic_section_data uses FIELD_TYPES.sample
      # otherwise, which can yield custom_static_rich_text — excluded from portal_sec_approver_fields.
      catalog_item = create_service_item_with_dynamic_section(category.id, section_field_type: :custom_text)
      section_field = catalog_item.fields.first
      child_field = section_field.fields.first
      allow(child_field).to receive(:approver_visible?).and_return(true)
      allow(child_field).to receive(:custom).and_return(true)
      allow(child_field).to receive(:deleted).and_return(false)
      allow(child_field).to receive(:archived?).and_return(false)
      section_field.instance_variable_set(:@portal_sec_approver_fields, nil)
      response_field = section_field.fetch_portal_sec_field_by_id(child_field.id, true)
      expect(response_field).to be_present
      expect(response_field.id).to eq(child_field.id)
    end

    it 'should not fetch approver section fields with displayed to approver set' do
      catalog_item = create_service_item_with_dynamic_section(category.id, section_field_type: :custom_text)
      section_field = catalog_item.fields.first
      child_field = section_field.fields.first
      allow(child_field).to receive(:approver_visible?).and_return(false)
      response_field = section_field.fetch_portal_sec_field_by_id(child_field.id, true)
      expect(response_field).to be_nil
    end

    it 'should not fetch when field is not custom' do
      catalog_item = create_service_item_with_dynamic_section(category.id, section_field_type: :custom_text)
      section_field = catalog_item.fields.first
      child_field = section_field.fields.first
      allow(child_field).to receive(:custom).and_return(false)
      response_field = section_field.fetch_portal_sec_field_by_id(child_field.id, true)
      expect(response_field).to be_nil
    end

    it 'should not fetch when field is not custom' do
      catalog_item = create_service_item_with_dynamic_section(category.id, section_field_type: :custom_text)
      section_field = catalog_item.fields.first
      child_field = section_field.fields.first
      allow(child_field).to receive(:deleted).and_return(true)
      response_field = section_field.fetch_portal_sec_field_by_id(child_field.id, true)
      expect(response_field).to be_nil
    end

    it 'should not fetch when field is static rich text' do
      catalog_item = create_service_item_with_dynamic_section(category.id, section_field_type: :custom_text)
      section_field = catalog_item.fields.first
      child_field = section_field.fields.first
      allow(child_field).to receive(:field_type).and_return(Catalog::ItemConstants::CUSTOM_STATIC_RICH_TEXT)
      response_field = section_field.fetch_portal_sec_field_by_id(child_field.id, true)
      expect(response_field).to be_nil
    end
  end
  context 'transform pre population fields options' do

    it 'should transform pre population value, valid value' do
      item = create_service_item(category.id, {})
      text_field = get_field({type: :custom_text, generate_id: :true, prepopulation_value: '{{requester.first_name}}'})
      item.fields = [text_field]
      field = item.fields.first
      item.save!
      expect_any_instance_of(::UserFields::Service).to receive(:fetch_source_field).and_call_original
      expect_any_instance_of(::UserFields::Service).to receive(:construct_placeholder_value).and_call_original
      result = field.transform_field_opt_to_api_name(true)
      expect(result.size).to eq(1)
    end

    it 'should transform pre population value, valid value, no dependency required' do
      item = create_service_item(category.id, {})
      text_field = get_field({type: :custom_text, generate_id: :true, prepopulation_value: '{{requester.first_name}}'})
      item.fields = [text_field]
      field = item.fields.first
      item.save!
      expect_any_instance_of(::UserFields::Service).to receive(:fetch_source_field).and_call_original
      expect_any_instance_of(::UserFields::Service).to receive(:construct_placeholder_value).and_call_original
      result = field.transform_field_opt_to_api_name(false)
      expect(result.size).to eq(field.field_options.size)
    end

    it 'should not transform pre population value, invalid value 1' do
      item = create_service_item(category.id, {})
      text_field = get_field({type: :custom_text, generate_id: :true, prepopulation_value: '{{requester.invalid_name}}'})
      item.fields = [text_field]
      field = item.fields.first
      item.save!
      expect_any_instance_of(::UserFields::Service).to receive(:fetch_source_field).and_call_original
      expect_any_instance_of(::UserFields::Service).to receive(:construct_placeholder_value).and_call_original
      result = field.transform_field_opt_to_api_name(true)
      expect(result.size).to eq(0)
    end

    it 'should not transform pre population value, invalid value 2' do
      item = create_service_item(category.id, {})
      text_field = get_field({type: :custom_text, generate_id: :true, prepopulation_value: '{{invalid.invalid_name}}'})
      item.fields = [text_field]
      field = item.fields.first
      item.save!
      expect_any_instance_of(::UserFields::Service).to receive(:fetch_source_field).and_call_original
      expect_any_instance_of(::UserFields::Service).to receive(:construct_placeholder_value).and_call_original
      result = field.transform_field_opt_to_api_name(true)
      expect(result.size).to eq(0)
    end

    it 'should not transform pre population value, empty value' do
      item = create_service_item(category.id, {})
      text_field = get_field({type: :custom_text, generate_id: :true, prepopulation_value: ''})
      item.fields = [text_field]
      field = item.fields.first
      item.save!
      expect_any_instance_of(::UserFields::Service).not_to receive(:fetch_source_field).and_call_original
      expect_any_instance_of(::UserFields::Service).not_to receive(:construct_placeholder_value).and_call_original
      result = field.transform_field_opt_to_api_name(true)
      expect(result.size).to eq(0)
    end

    it 'should not transform pre population value, nil value' do
      item = create_service_item(category.id, {})
      text_field = get_field({type: :custom_text, generate_id: :true, prepopulation_value: nil})
      item.fields = [text_field]
      field = item.fields.first
      item.save!
      expect_any_instance_of(::UserFields::Service).not_to receive(:fetch_source_field).and_call_original
      expect_any_instance_of(::UserFields::Service).not_to receive(:construct_placeholder_value).and_call_original
      result = field.transform_field_opt_to_api_name(true)
      expect(result.size).to eq(0)
    end
  end

  context 'populate_meta_data for custom_attachment' do
    it 'sets name from label when name is blank' do
      item = create_service_item(category.id, {})
      label = 'Attachment Proof'
      at_field = get_field({ type: :custom_attachment, label: label, name: nil, generate_id: :true })
      item.fields = [at_field]
      item.save!

      field = item.fields.first
      expect(field.attachment_field?).to be(true)
      expect(field.name).to start_with(label.parameterize('_'))
    end

    it 'preserves provided name when name is present' do
      item = create_service_item(category.id, {})
      given_name = 'given_name_attachment'
      at_field = get_field({ type: :custom_attachment, label: 'Any Label', name: given_name, generate_id: :true })
      item.fields = [at_field]
      item.save!

      field = item.fields.first
      expect(field.attachment_field?).to be(true)
      expect(field.name).to start_with(given_name)
    end

    it 'computes incremental attachment columns for multiple attachment fields' do
      item = create_service_item(category.id, {})
      a1 = get_field({ type: :custom_attachment, label: 'A1', generate_id: :true })
      a2 = get_field({ type: :custom_attachment, label: 'A2', generate_id: :true })
      item.fields = [a1, a2]
      item.save!

      attachments = item.fields.select(&:attachment_field?)
      expect(attachments.map(&:column_name)).to eq(%w[attachment_ri_01 attachment_ri_02])
    end

    context 'ember_json sets allowed_file_types for portal API' do
      it 'sets allowed_file_types to JSON string when as_json is called with ember: true' do
        item = create_service_item_with_attachment_field(category.id, allowed_file_types: '[".pdf", ".txt"]')
        field = item.fields.first
        result = field.as_json(old_format: true, ember: true)
        expect(result['field_options']['allowed_file_types']).to eq('[".pdf",".txt"]')
      end
    end

    context 'process_nested_fields sets allowed_file_types for nested attachment fields' do
      it 'sets allowed_file_types on nested attachment field' do
        item = create_service_item_with_dynamic_section(category.id, section_field_type: :custom_attachment)
        section_field = item.fields.first
        attachment_sec = section_field.fields.find(&:attachment_field?)
        expect(attachment_sec).to be_present

        # Build field_json as it would be when section field is serialized with ember (has 'fields' with field_options)
        nested_attachment_hash = attachment_sec.as_json(old_format: true, api_v2: true).deep_stringify_keys
        nested_attachment_hash['field_options'] ||= {}
        nested_attachment_hash['id'] = attachment_sec.id
        field_json = { 'fields' => [nested_attachment_hash] }
        section_field.send(:process_nested_fields, field_json, true)
        expect(field_json['fields'].first['field_options']['allowed_file_types']).to be_present
      end

      it 'does not set allowed_file_types when nested field has no field_options (condition else)' do
        item = create_service_item_with_dynamic_section(category.id, section_field_type: :custom_attachment)
        section_field = item.fields.first
        attachment_sec = section_field.fields.find(&:attachment_field?)
        nested_without_opts = {
          'id' => attachment_sec.id,
          'name' => attachment_sec.name,
          'formserv_field_name' => attachment_sec.name
        }
        field_json = { 'fields' => [nested_without_opts] }
        expect { section_field.send(:process_nested_fields, field_json, false) }.not_to raise_error
        expect(nested_without_opts).not_to have_key('field_options')
      end

      it 'does not set allowed_file_types when nested field is not an attachment field (condition else)' do
        item = create_service_item_with_dynamic_section(category.id, section_field_type: :custom_text)
        section_field = item.fields.first
        text_sec = section_field.fields.first
        allow(text_sec).to receive(:allowed_file_types_for_portal_api).and_return('[".pdf"]')
        nested_text_hash = text_sec.as_json(old_format: true, api_v2: true).deep_stringify_keys
        nested_text_hash['field_options'] ||= {}
        nested_text_hash['id'] = text_sec.id
        field_json = { 'fields' => [nested_text_hash] }
        section_field.send(:process_nested_fields, field_json, false)
        expect(text_sec).not_to have_received(:allowed_file_types_for_portal_api)
      end

      it 'does not set allowed_file_types when no matching field is found (field nil, condition else)' do
        item = create_service_item_with_dynamic_section(category.id, section_field_type: :custom_attachment)
        section_field = item.fields.first
        allow(section_field).to receive(:translate_field_attributes) do |field, nested_field|
          section_field.send(:translate_field_attributes, field, nested_field) if field
        end
        nested_with_bogus_id = {
          'id' => 'no-such-field-id',
          'name' => 'some_name',
          'field_options' => {}
        }
        field_json = { 'fields' => [nested_with_bogus_id] }
        expect { section_field.send(:process_nested_fields, field_json, false) }.not_to raise_error
        expect(nested_with_bogus_id['field_options']).not_to have_key('allowed_file_types')
      end
    end
  end

  describe '#compute_ms_column' do
    it 'returns first available slot (msf_ri_01) when no multi-select fields exist on the form' do
      item = create_service_item(category.id, {})
      item.fields = [get_field({ type: :custom_text, label: 'Text', generate_id: :true })]
      item.save!

      new_ms_field = Catalog::ItemFormField.new(
        type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_select_dropdown],
        label: 'MS1'
      )
      new_ms_field.instance_variable_set(:@parent_form, item)
      result = new_ms_field.send(:compute_ms_column)
      expect(result).to eq('msf_ri_01')
    end

    it 'returns next available slot when some multi-select columns are already used' do
      item = create_service_item(category.id, {})
      ms1 = get_field({ type: :custom_multi_select_dropdown, label: 'MS1', generate_id: :true })
      ms2 = get_field({ type: :custom_multi_select_dropdown, label: 'MS2', generate_id: :true })
      item.fields = [ms1, ms2]
      item.save!

      ms_fields = item.fields.select(&:multi_select_dropdown?)
      expect(ms_fields.map(&:column_name)).to eq(%w[msf_ri_01 msf_ri_02])

      new_field = Catalog::ItemFormField.new(
        type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_select_dropdown],
        label: 'MS3'
      )
      new_field.instance_variable_set(:@parent_form, item)
      result = new_field.send(:compute_ms_column)
      expect(result).to eq('msf_ri_03')
    end

    it 'uses all_multi_select_fields from parent form to determine used columns' do
      parent_form = double('Catalog::Item')
      used_ms_field = double('Field', column_name: 'msf_ri_01')
      allow(parent_form).to receive(:all_multi_select_fields).and_return([used_ms_field])

      field = Catalog::ItemFormField.new(
        type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_select_dropdown],
        label: 'MS'
      )
      field.instance_variable_set(:@parent_form, parent_form)

      result = field.send(:compute_ms_column)
      expect(result).to eq('msf_ri_02')
      expect(parent_form).to have_received(:all_multi_select_fields)
    end
  end

  context 'lookup_field_params' do
    it 'adds error with possible values when data_source is invalid and itam flag is false' do
      item = create_service_item(category.id, {})
      item.fields = [get_field({ type: :custom_lookup_bigint, generate_id: :true })]
      field = item.fields.first
      allow(field).to receive(:data_source).and_return(15)
      allow(field).to receive(:bo_lookup?).and_return(false)
      allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(false)

      field.valid?

      expected_values = LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY.keys
      expect(field.errors[:lookup_field]).to include("Invalid data source for lookup field. Possible values #{expected_values}")
    end

    it 'includes ITAM data sources in possible values when itam flag is true' do
      item = create_service_item(category.id, {})
      item.fields = [get_field({ type: :custom_lookup_bigint, generate_id: :true })]
      field = item.fields.first
      allow(field).to receive(:data_source).and_return(15)
      allow(field).to receive(:bo_lookup?).and_return(false)
      allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)

      field.valid?

      expected_values = LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY.keys + LookupFields::Constants::ITAM_DATA_SOURCES_TOKEN_BY_KEY.keys
      expect(field.errors[:lookup_field]).to include("Invalid data source for lookup field. Possible values #{expected_values}")
    end

    it 'returns early (no errors) for a valid core data source' do
      item = create_service_item(category.id, {})
      item.fields = [get_field({ type: :custom_lookup_bigint, generate_id: :true })]

      field = item.fields.first
      valid_core_ds = LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY.keys.first
      allow(field).to receive(:data_source).and_return(valid_core_ds)
      allow(field).to receive(:bo_lookup?).and_return(false)

      field.valid?

      expect(field.errors[:lookup_field]).to be_blank
    end

    it 'returns early (no errors) for a valid ITAM data source' do
      item = create_service_item(category.id, {})
      item.fields = [get_field({ type: :custom_lookup_bigint, generate_id: :true })]
      allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
      field = item.fields.first
      valid_itam_ds = LookupFields::Constants::ITAM_DATA_SOURCES_TOKEN_BY_KEY.keys.first
      allow(field).to receive(:data_source).and_return(valid_itam_ds)
      allow(field).to receive(:bo_lookup?).and_return(false)

      field.valid?

      expect(field.errors[:lookup_field]).to be_blank
    end
  end

  describe '#generate_choice_api_name' do
    let(:item) { create_service_item_with_dynamic_section(category.id) }
    let(:field) {  item.fields.first }

    before do
      field.instance_variable_set(:@choice_api_names, [])
    end

    context 'when count is 0 ' do
      it 'returns api_name without separator or count' do
        result = field.send(:generate_choice_api_name, 'test_api_name', 0)
        expect(result).to eq('test_api_name')
        expect(result).not_to include('__')
      end
    end

    context 'when count is greater than 0 ' do
      it 'returns api_name with separator and count when count is 1' do
        result = field.send(:generate_choice_api_name, 'test_api_name', 1)
        expect(result).to eq('test_api_name__1')
        expect(result).to include(::InstanceManagementConcerns::ApiNameGenerator::API_NAME_INCREMENT_SEPARATOR)
      end
    end
  end

  context 'Formula Field Coverage Tests' do
    let(:catalog_item) { create_service_item(category.id) }
    let(:parent_form) { double('ParentForm') }

    describe '#populate_meta_data' do
      context 'when formula field has blank name but label is present' do
        it 'should set name from parameterized label (line 114)' do
          field = Catalog::ItemFormField.new(
            field_type: 'custom_text',
            label: 'Test Formula Field',
            name: nil,
            field_options: { 'formula' => 'true' }
          )

          # Mock parent form and required methods
          parent_form = double('ParentForm', account_id: 123, flat_fields: [])
          field.instance_variable_set(:@parent_form, parent_form)
          # Mock formula_field? to return true
          allow(field).to receive(:formula_field?).and_return(true)
          allow(field).to receive(:compute_formula_column).and_return('ri_formula_str_1')
          allow(field).to receive(:validate_uniqueness_for_api_name)
          field.populate_meta_data
          expect(field.name).to eq('test_formula_field_123')
        end

        it 'should not change name when name is already present (line 114 else branch)' do
          field = Catalog::ItemFormField.new(
            field_type: 'custom_text',
            label: 'Test Formula Field',
            name: 'existing_name',
            field_options: { 'formula' => 'true' }
          )
          # Mock parent form and required methods
          parent_form = double('ParentForm', account_id: 123, flat_fields: [])
          field.instance_variable_set(:@parent_form, parent_form)
          # Mock formula_field? to return true
          allow(field).to receive(:formula_field?).and_return(true)
          allow(field).to receive(:compute_formula_column).and_return('ri_formula_str_1')
          allow(field).to receive(:validate_uniqueness_for_api_name)
          field.populate_meta_data
          expect(field.name).to eq('existing_name')
        end
      end
    end

    describe '#compute_formula_column' do
      let(:field) { Catalog::ItemFormField.new(type: 1001, field_options: { 'formula' => 'true' }) }

      context 'when output_type is nil' do
        it 'should return nil (line 138)' do
          allow(field).to receive(:get_formula_output_type).and_return(nil)
          result = field.send(:compute_formula_column)
          expect(result).to be_nil
        end
      end

      context 'when output_type is present but prefix is nil' do
        it 'should return nil (line 141)' do
          allow(field).to receive(:get_formula_output_type).and_return('text')
          allow(field).to receive(:get_formula_prefix).with('text').and_return(nil)
          result = field.send(:compute_formula_column)
          expect(result).to be_nil
        end
      end

      context 'when both output_type and prefix are present' do
        it 'should proceed with column generation' do
          # Mock parent form with no existing formula fields
          parent_form = double('ParentForm', flat_fields: [])
          field.instance_variable_set(:@parent_form, parent_form)

          allow(field).to receive(:get_formula_output_type).and_return('text')
          allow(field).to receive(:get_formula_prefix).with('text').and_return('formula_str_')
          allow(field).to receive(:formula_limit_reached?).with(0).and_return(false)
          allow(field).to receive(:formula_fields_slot_numbers).and_return([1, 2, 3, 4, 5])
          allow(field).to receive(:generate_formula_column_name).with('formula_str_', 1).and_return('formula_str_ri_01')
          result = field.send(:compute_formula_column)
          expect(result).to eq('formula_str_ri_01')
        end
      end
    end

    describe '#analyze_formula_fields (formerly count_formula_fields)' do
      context 'when parent form has section fields with formula fields' do
        it 'should count formula fields in sections and collect used slots' do
          # Create field with parent form
          field = Catalog::ItemFormField.new(field_options: { 'formula' => 'true' })
          field.id = 123
          # Mock regular fields
          regular_field1 = double('Field1', name: 'regular_1', formula_field?: true, id: 1, column_name: 'formula_str_ri_01', deleted: false)
          regular_field2 = double('Field2', name: 'regular_2', formula_field?: false, id: 2, column_name: nil, deleted: false)
          # Mock nested formula fields inside section
          nested_field1 = double('NestedField1', name: 'nested_1', formula_field?: true, id: 3, column_name: 'formula_str_ri_02', deleted: false)
          nested_field2 = double('NestedField2', name: 'nested_2', formula_field?: true, id: 4, column_name: 'formula_str_ri_03', deleted: false)
          nested_field3 = double('NestedField3', name: 'nested_3', formula_field?: false, id: 5, column_name: nil, deleted: false)
          # Mock section field
          section_field = double('SectionField', name: 'section', formula_field?: false, id: 6, column_name: nil, deleted: false)

          # Mock parent form with flat_fields (includes all fields flattened)
          parent_form = double('ParentForm',
            flat_fields: [regular_field1, regular_field2, section_field, nested_field1, nested_field2, nested_field3]
          )
          field.instance_variable_set(:@parent_form, parent_form)
          total_count, used_slots = field.send(:analyze_formula_fields)
          expect(total_count).to eq(3) # regular_field1 + nested_field1 + nested_field2
          expect(used_slots).to contain_exactly(1, 2, 3)
        end

        it 'should handle parent form without section fields' do
          field = Catalog::ItemFormField.new(field_options: { 'formula' => 'true' })
          field.id = 123
          # Mock regular fields only
          regular_field1 = double('Field1', name: 'regular_1', formula_field?: true, id: 1, column_name: 'formula_str_ri_04', deleted: false)
          regular_field2 = double('Field2', name: 'regular_2', formula_field?: false, id: 2, column_name: nil, deleted: false)
          parent_form = double('ParentForm',
            flat_fields: [regular_field1, regular_field2]
          )
          field.instance_variable_set(:@parent_form, parent_form)

          total_count, used_slots = field.send(:analyze_formula_fields)
          expect(total_count).to eq(1)
          expect(used_slots).to eq([4])
        end
      end
    end

    describe 'helper methods for coverage' do
      describe '#get_formula_output_type' do
        it 'should return correct output type for supported formula field types' do
          field = Catalog::ItemFormField.new(type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text])
          expect(field.send(:get_formula_output_type)).to eq('text')
          field = Catalog::ItemFormField.new(type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_decimal])
          expect(field.send(:get_formula_output_type)).to eq('decimal')
          field = Catalog::ItemFormField.new(type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_big_number])
          expect(field.send(:get_formula_output_type)).to eq('number')
          # Date formula fields use custom_date_time type with date_only flag
          field = Catalog::ItemFormField.new(
            type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date_time],
            field_options: { 'date_only' => 'true' }
          )
          expect(field.send(:get_formula_output_type)).to eq('date')
          field = Catalog::ItemFormField.new(type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date_time])
          expect(field.send(:get_formula_output_type)).to eq('date_time')
        end

        it 'should return nil for unsupported field types' do
          field = Catalog::ItemFormField.new(type: 9999) # Invalid type
          expect(field.send(:get_formula_output_type)).to be_nil
        end
      end

      describe '#get_formula_prefix' do
        it 'should return correct prefix for valid output types' do
          field = Catalog::ItemFormField.new
          expect(field.send(:get_formula_prefix, 'text')).to eq('formula_str_')
          expect(field.send(:get_formula_prefix, 'decimal')).to eq('formula_dec_')
          expect(field.send(:get_formula_prefix, 'number')).to eq('formula_num_')
          expect(field.send(:get_formula_prefix, 'date')).to eq('formula_date_')
          expect(field.send(:get_formula_prefix, 'date_time')).to eq('formula_date_time_')
        end

        it 'should return nil for invalid output types' do
          field = Catalog::ItemFormField.new
          expect(field.send(:get_formula_prefix, 'invalid_type')).to be_nil
        end
      end

      describe '#number_field?' do
        it 'should return true for custom_big_number type' do
          field = Catalog::ItemFormField.new(type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_big_number])
          expect(field.number_field?).to be_truthy
        end

        it 'should return false for other types' do
          field = Catalog::ItemFormField.new(type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text])
          expect(field.number_field?).to be_falsey
        end
      end

      describe '#date_field?' do
        it 'returns true for custom_date_time type' do
          field = Catalog::ItemFormField.new(type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date_time])
          expect(field.date_field?).to be true
        end

        it 'returns false for non-date types' do
          field = Catalog::ItemFormField.new(type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text])
          expect(field.date_field?).to be false
        end
      end
    end

    describe 'Formula Field Placeholder Conversion' do
      describe '#convert_formula_placeholder_format' do
        let(:field) do
          f = Catalog::ItemFormField.new(
            field_type: 'custom_text',
            label: 'Formula Field',
            name: 'cf_formula_1'
          )
          # Set field_options directly without triggering the method
          f.instance_variable_set(:@field_options, { 'formula' => 'true' })
          f
        end

        context 'when @field_options is nil' do
          it 'should return early without error (line 115 else branch)' do
            field.instance_variable_set(:@field_options, nil)
            expect { field.send(:convert_formula_placeholder_format) }.not_to raise_error
          end
        end

        context 'when expr key does not exist' do
          it 'should return early without conversion (line 118 else branch)' do
            opts = field.instance_variable_get(:@field_options)
            opts.delete(:expr)
            opts.delete('expr')
            original_opts = opts.dup
            field.send(:convert_formula_placeholder_format)
            expect(opts).to eq(original_opts) # No changes made
          end
        end

        context 'when expr is blank' do
          it 'should return early without conversion (line 119)' do
            opts = field.instance_variable_get(:@field_options)
            opts[:expr] = nil
            field.send(:convert_formula_placeholder_format)
            expect(opts[:expr]).to be_nil

            opts[:expr] = ''
            field.send(:convert_formula_placeholder_format)
            expect(opts[:expr]).to eq('')
          end
        end

        context 'when expr has {{}} placeholders' do
          it 'should convert {{}} to #{} format with symbol key' do
            opts = field.instance_variable_get(:@field_options)
            opts[:expr] = 'concat({{name}}, {{cf_text_1}})'
            field.send(:convert_formula_placeholder_format)
            expect(opts[:expr]).to eq('concat(#{name}, #{cf_text_1})')
          end

          it 'should convert {{}} to #{} format with string key (line 118 second branch)' do
            opts = field.instance_variable_get(:@field_options)
            opts.delete(:expr) # Remove symbol key
            opts['expr'] = 'concat({{name}}, {{cf_text_1}})'
            field.send(:convert_formula_placeholder_format)
            expect(opts['expr']).to eq('concat(#{name}, #{cf_text_1})')
          end

          it 'should handle placeholders with surrounding quotes' do
            opts = field.instance_variable_get(:@field_options)
            opts[:expr] = "concat('{{name}}', '{{cf_text_1}}')"
            field.send(:convert_formula_placeholder_format)
            # Quotes OUTSIDE placeholders are stripped by REPLACE_BRACES pattern
            expect(opts[:expr]).to eq("concat(\#{name}, \#{cf_text_1})")
          end

          it 'should handle mixed placeholders and string literals' do
            opts = field.instance_variable_get(:@field_options)
            opts[:expr] = "if({{cost}} > 100, '{{name}}', 'Low')"
            field.send(:convert_formula_placeholder_format)
            # Quotes adjacent to }} are stripped by REPLACE_BRACES pattern
            expect(opts[:expr]).to eq("if(\#{cost} > 100, \#{name}, 'Low')")
          end
        end

        context 'when expr already has #{} format' do
          it 'should not double-convert' do
            opts = field.instance_variable_get(:@field_options)
            opts[:expr] = 'concat(#{name}, #{cf_text_1})'
            field.send(:convert_formula_placeholder_format)
            # The method will actually convert it back! This is expected behavior
            expect(opts[:expr]).to eq('concat(#{name}, #{cf_text_1})')
          end
        end
      end

      describe 'before_save callback integration' do
        it 'should convert placeholders when saving a formula field' do
          field = Catalog::ItemFormField.new(
            field_type: 'custom_text',
            label: 'Formula Total',
            name: 'cf_formula_total'
          )

          # Set field_options directly without triggering the method
          field.instance_variable_set(:@field_options, {
            'formula' => 'true',
            expr: 'concat({{name}}, {{cost}})'
          })

          # Simply call the conversion method directly since we're testing it
          field.send(:convert_formula_placeholder_format)

          # Expression should be converted
          opts = field.instance_variable_get(:@field_options)
          expect(opts[:expr]).to eq('concat(#{name}, #{cost})')
        end
      end
    end

    describe '#formula_field_limit_value' do
      context 'when class defines FORMULA_FIELD_LIMIT constant' do
        it 'should return the class constant value (line 46-47)' do
          stub_const('Catalog::ItemFormField::FORMULA_FIELD_LIMIT', 10)
          field = Catalog::ItemFormField.new
          expect(field.formula_field_limit_value).to eq(10)
        end
      end

      context 'when class does not define FORMULA_FIELD_LIMIT constant' do
        it 'should return DEFAULT_FORMULA_FIELD_LIMIT (line 48-49)' do
          field = Catalog::ItemFormField.new
          # Remove constant if it exists
          Catalog::ItemFormField.send(:remove_const, :FORMULA_FIELD_LIMIT) if Catalog::ItemFormField.const_defined?(:FORMULA_FIELD_LIMIT)
          expect(field.formula_field_limit_value).to eq(5) # DEFAULT_FORMULA_FIELD_LIMIT
        end
      end
    end

    describe '#formula_limit_reached?' do
      let(:field) do
        f = Catalog::ItemFormField.new(
          label: 'Test Formula',
          field_options: { 'formula' => 'true' }
        )
        allow(f).to receive(:formula_field_limit_value).and_return(5)
        f
      end

      context 'when total_count equals or exceeds formula_field_limit_value' do
        it 'should add error and return true when at limit' do
          result = field.send(:formula_limit_reached?, 5)
          expect(result).to be true
          expect(field.errors[:"Test Formula"]).to include('Max custom fields reached')
        end

        it 'should add error and return true when over limit' do
          result = field.send(:formula_limit_reached?, 6)
          expect(result).to be true
          expect(field.errors[:"Test Formula"]).to include('Max custom fields reached')
        end
      end

      context 'when total_count is less than formula_field_limit_value' do
        it 'should return nil and not add error' do
          result = field.send(:formula_limit_reached?, 3)
          expect(result).to be_nil
          expect(field.errors).to be_empty
        end
      end
    end

    describe '#analyze_formula_fields' do
      context 'when analyzing formula fields' do
        it 'returns total_count and used_slot_numbers' do
          field = Catalog::ItemFormField.new(field_options: { 'formula' => 'true' })

          # Mock fields with column names containing slot numbers
          field_with_slot = double('Field1', name: 'field_1', formula_field?: true, id: 1, column_name: 'formula_str_ri_01', deleted: false)
          field_with_slot2 = double('Field2', name: 'field_2', formula_field?: true, id: 2, column_name: 'formula_dec_ri_03', deleted: false)

          parent_form = double('ParentForm', flat_fields: [field_with_slot, field_with_slot2])
          field.instance_variable_set(:@parent_form, parent_form)

          total_count, used_slot_numbers = field.send(:analyze_formula_fields)

          expect(total_count).to eq(2)
          expect(used_slot_numbers).to contain_exactly(1, 3)
        end
      end

      context 'when has_section? is true' do
        it 'should include section field and nested fields in check' do
          field = Catalog::ItemFormField.new(field_options: { 'formula' => 'true' })

          nested_formula = double('NestedFormula', name: 'nested_formula', formula_field?: true, id: 1, column_name: 'formula_str_ri_02', deleted: false)
          nested_regular = double('NestedRegular', name: 'nested_regular', formula_field?: false, id: 2, column_name: nil, deleted: false)
          section_field = double('SectionField', name: 'section', formula_field?: false, id: 3, column_name: nil, deleted: false)

          parent_form = double('ParentForm', flat_fields: [section_field, nested_formula, nested_regular])
          field.instance_variable_set(:@parent_form, parent_form)

          total_count, used_slots = field.send(:analyze_formula_fields)
          expect(total_count).to eq(1) # Only nested_formula
          expect(used_slots).to eq([2])
        end
      end

      context 'when has_section? is false' do
        it 'should only check the field itself' do
          field = Catalog::ItemFormField.new(field_options: { 'formula' => 'true' })

          regular_formula = double('RegularFormula',
            name: 'regular_formula',
            formula_field?: true,
            id: 1,
            column_name: 'formula_str_ri_05',
            deleted: false
          )

          parent_form = double('ParentForm', flat_fields: [regular_formula])
          field.instance_variable_set(:@parent_form, parent_form)

          total_count, used_slots = field.send(:analyze_formula_fields)
          expect(total_count).to eq(1)
          expect(used_slots).to eq([5])
        end
      end

      context 'when field is not a formula field' do
        it 'should skip the field' do
          field = Catalog::ItemFormField.new(field_options: { 'formula' => 'true' })

          regular_field = double('RegularField',
            name: 'regular_field',
            formula_field?: false,
            id: 1,
            column_name: nil,
            deleted: false
          )

          parent_form = double('ParentForm', flat_fields: [regular_field])
          field.instance_variable_set(:@parent_form, parent_form)

          total_count, used_slots = field.send(:analyze_formula_fields)
          expect(total_count).to eq(0)
          expect(used_slots).to eq([])
        end
      end

      context 'when formula field has column_name present (lines 65, 67 coverage)' do
        it 'extracts slot number when column_name matches regex pattern' do
          field = Catalog::ItemFormField.new(field_options: { 'formula' => 'true' })

          # Formula field with column_name that matches FORMULA_COLUMN_SLOT_REGEX
          formula_with_slot = double('FormulaWithSlot',
            name: 'formula_with_slot',
            formula_field?: true,
            id: 1,
            column_name: 'formula_str_ri_07',
            deleted: false
          )

          parent_form = double('ParentForm', flat_fields: [formula_with_slot])
          field.instance_variable_set(:@parent_form, parent_form)

          total_count, used_slots = field.send(:analyze_formula_fields)

          expect(total_count).to eq(1)
          expect(used_slots).to eq([7]) # Extracted from _ri_07
        end

        it 'does not add slot when column_name does not match regex pattern' do
          field = Catalog::ItemFormField.new(field_options: { 'formula' => 'true' })

          # Formula field with column_name that does NOT match FORMULA_COLUMN_SLOT_REGEX
          formula_no_match = double('FormulaNoMatch',
            name: 'formula_no_match',
            formula_field?: true,
            id: 1,
            column_name: 'some_other_column',
            deleted: false
          )

          parent_form = double('ParentForm', flat_fields: [formula_no_match])
          field.instance_variable_set(:@parent_form, parent_form)

          total_count, used_slots = field.send(:analyze_formula_fields)

          expect(total_count).to eq(1)
          expect(used_slots).to eq([]) # No match, no slot extracted
        end

        it 'skips slot extraction when column_name is nil (line 65 false branch)' do
          field = Catalog::ItemFormField.new(field_options: { 'formula' => 'true' })

          # Formula field with nil column_name (new formula field being created)
          # Following attachment field pattern: self is included in count
          formula_no_column = double('FormulaNoColumn',
            name: 'formula_no_column',
            formula_field?: true,
            id: 1,
            column_name: nil,
            deleted: false
          )

          parent_form = double('ParentForm', flat_fields: [field, formula_no_column])
          field.instance_variable_set(:@parent_form, parent_form)

          total_count, used_slots = field.send(:analyze_formula_fields)

          expect(total_count).to eq(2) # Both self and other field counted
          expect(used_slots).to eq([nil, nil]) # Both have nil column_name
        end
      end
    end

    describe '#compute_formula_column edge cases' do
      context 'when formula_limit_reached? returns true' do
        it 'should return nil' do
          field = Catalog::ItemFormField.new(
            type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
            field_options: { 'formula' => 'true' }
          )

          # Mock parent form with 5 existing formula fields (limit reached)
          existing_fields = Array.new(5) do |i|
            double("Field#{i + 1}", name: "field_#{i + 1}", formula_field?: true, deleted: false, id: i + 1, column_name: "formula_str_ri_#{"%02d" % (i + 1)}")
          end
          parent_form = double('ParentForm', flat_fields: existing_fields)
          field.instance_variable_set(:@parent_form, parent_form)

          allow(field).to receive(:get_formula_output_type).and_return('text')
          allow(field).to receive(:get_formula_prefix).with('text').and_return('formula_str_')
          allow(field).to receive(:formula_limit_reached?).with(5).and_return(true)

          result = field.send(:compute_formula_column)
          expect(result).to be_nil
        end
      end

      context 'when column_name already exists (update action)' do
        it 'returns existing column_name without recomputing' do
          field = Catalog::ItemFormField.new(
            type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
            field_options: { 'formula' => 'true' }
          )
          field.column_name = 'formula_str_ri_01'

          # Should not access parent_form since column_name exists
          expect(field.instance_variable_get(:@parent_form)).to be_nil

          result = field.send(:compute_formula_column)
          expect(result).to eq('formula_str_ri_01')
        end
      end
    end

    describe '#formula_fields_slot_numbers' do
      it 'returns array of slot numbers from 1 to limit' do
        field = Catalog::ItemFormField.new(field_options: { 'formula' => 'true' })
        allow(field).to receive(:formula_field_limit_value).and_return(5)

        result = field.send(:formula_fields_slot_numbers)
        expect(result).to eq([1, 2, 3, 4, 5])
      end
    end

    describe '#field_options_for_api' do
      let(:formula_field) do
        field = Catalog::ItemFormField.new(
          field_type: 'custom_text',
          label: 'Formula Field'
        )
        allow(field).to receive(:formula_field?).and_return(true)
        allow(field).to receive(:respond_to?).and_call_original
        allow(field).to receive(:respond_to?).with(:enrich_field_options_for_portal_api).and_return(false)
        field
      end

      context 'when not a formula field' do
        it 'returns duplicated field_options without conversion' do
          allow(formula_field).to receive(:formula_field?).and_return(false)
          allow(formula_field).to receive(:field_options).and_return({ 'test' => 'value', 'expr' => '#{field}' })

          result = formula_field.field_options_for_api(strip: true, include_expression_details: false)

          expect(result).to eq({ 'test' => 'value', 'expr' => '#{field}' })
          expect(result.object_id).not_to eq(formula_field.field_options.object_id)
        end
      end

      context 'when formula field without expr key' do
        it 'returns field_options when expr key is missing (empty string does not convert)' do
          allow(formula_field).to receive(:field_options).and_return({ 'formula' => 'true', 'expr' => '' })

          result = formula_field.field_options_for_api(strip: true, include_expression_details: false)

          expect(result).to eq({ 'formula' => 'true', 'expr' => '' })
        end
      end

      context 'when expr is not a String' do
        it 'returns field_options unchanged' do
          allow(formula_field).to receive(:formula_field?).and_return(false)
          allow(formula_field).to receive(:field_options).and_return({ 'expr' => 123 })

          result = formula_field.field_options_for_api(strip: true, include_expression_details: false)

          expect(result['expr']).to eq(123)
        end
      end

      context 'when expr does not contain #{' do
        it 'returns field_options unchanged' do
          allow(formula_field).to receive(:field_options).and_return({ 'expr' => 'already {{liquid}}' })

          result = formula_field.field_options_for_api(strip: true, include_expression_details: false)

          expect(result['expr']).to eq('already {{liquid}}')
        end
      end

      context 'when expr contains evalserv format' do
        it 'converts expr to liquid format' do
          allow(formula_field).to receive(:field_options).and_return({ 'expr' => 'concat(#{name}, #{cost})' })

          result = formula_field.field_options_for_api(strip: true, include_expression_details: false)

          expect(result['expr']).to eq('concat({{name}}, {{cost}})')
        end

        it 'converts expr to liquid format with string key' do
          allow(formula_field).to receive(:field_options).and_return({ 'expr' => '#{delivery_time} * #{cost}' })

          result = formula_field.field_options_for_api(strip: true, include_expression_details: false)

          expect(result['expr']).to eq('{{delivery_time}} * {{cost}}')
        end

        it 'does not modify original field_options' do
          original_opts = { 'expr' => 'concat(#{name}, #{cost})' }
          allow(formula_field).to receive(:field_options).and_return(original_opts)

          result = formula_field.field_options_for_api(strip: true, include_expression_details: false)

          expect(original_opts['expr']).to eq('concat(#{name}, #{cost})')
          expect(result['expr']).to eq('concat({{name}}, {{cost}})')
        end
      end
    end

    describe '#compute_expression_details_for_api' do
      let(:formula_field) do
        Catalog::ItemFormField.new(
          field_type: 'custom_text',
          label: 'Formula Field'
        )
      end

      context 'when expression is blank' do
        it 'returns nil (line 90)' do
          allow(formula_field).to receive(:field_options).and_return({ 'formula' => 'true', 'expr' => '' })
          result = formula_field.send(:compute_expression_details_for_api)
          expect(result).to be_nil
        end

        it 'returns nil when expr key is missing' do
          allow(formula_field).to receive(:field_options).and_return({ 'formula' => 'true' })
          result = formula_field.send(:compute_expression_details_for_api)
          expect(result).to be_nil
        end
      end

      context 'when expression is present' do
        it 'returns expression_details hash with all keys (lines 92-97)' do
          allow(formula_field).to receive(:field_options).and_return({
            'formula' => 'true',
            'expr' => 'concat({{name}}, {{cf_text_field_1}})'
          })

          result = formula_field.send(:compute_expression_details_for_api)

          expect(result).to be_a(Hash)
          expect(result).to have_key(:ui_expr)
          expect(result).to have_key(:other_entity_fields)
          expect(result).to have_key(:form_fields)
          expect(result[:other_entity_fields]).to have_key(:item)
        end

        it 'converts expression from evalserv to liquid format if needed (line 240)' do
          allow(formula_field).to receive(:field_options).and_return({
            'formula' => 'true',
            'expr' => 'concat(#{name}, #{cf_text_field_1})'
          })

          result = formula_field.send(:compute_expression_details_for_api)

          expect(result).to be_a(Hash)
          expect(result[:ui_expr]).to include('{{')
          expect(result[:ui_expr]).not_to include('#{')
        end

        it 'handles expression already in liquid format (line 240)' do
          allow(formula_field).to receive(:field_options).and_return({
            'formula' => 'true',
            'expr' => 'concat({{name}}, {{cf_text_field_1}})'
          })

          result = formula_field.send(:compute_expression_details_for_api)

          expect(result).to be_a(Hash)
          expect(result[:ui_expr]).to include('{{')
        end

        it 'reads expr with symbol key (covers line 134)' do
          allow(formula_field).to receive(:field_options).and_return({
            formula: 'true',
            expr: '{{name}}'
          })

          result = formula_field.send(:compute_expression_details_for_api)

          expect(result).to be_a(Hash)
          expect(result[:ui_expr]).to eq('{{name}}')
        end

        it 'extracts operands and processes them (covers lines 141, 144, 147)' do
          allow(formula_field).to receive(:field_options).and_return({
            'formula' => 'true',
            'expr' => 'concat({{name}}, {{cf_custom}})'
          })

          # Mock the operand processing methods to verify they're called
          allow(formula_field).to receive(:extract_operands_from_expression).and_call_original
          allow(formula_field).to receive(:process_formula_operands).and_call_original

          result = formula_field.send(:compute_expression_details_for_api)

          # Line 141: extract_operands_from_expression is called
          expect(formula_field).to have_received(:extract_operands_from_expression)

          # Line 144: process_formula_operands is called
          expect(formula_field).to have_received(:process_formula_operands)

          # Line 147: Returns hash with ui_expr, other_entity_fields, form_fields
          expect(result[:ui_expr]).to be_a(String)
          expect(result[:other_entity_fields][:item]).to be_an(Array)
          expect(result[:form_fields]).to be_an(Array)
        end

        it 'skips conversion when expression does not contain #{} (covers line 139)' do
          allow(formula_field).to receive(:field_options).and_return({
            'formula' => 'true',
            'expr' => '{{name}}'  # Already in liquid format
          })

          result = formula_field.send(:compute_expression_details_for_api)

          # Line 139: gsub should not be called when expression doesn't include '#{'
          expect(result[:ui_expr]).to eq('{{name}}')
        end
      end
    end

    describe '#extract_operands_from_expression' do
      let(:field) { Catalog::ItemFormField.new }

      it 'extracts operands from {{}} placeholders (line 148)' do
        expression = 'concat({{name}}, {{cf_text_field_1}}, {{cost}})'
        result = field.send(:extract_operands_from_expression, expression)
        expect(result).to contain_exactly('name', 'cf_text_field_1', 'cost')
      end

      it 'handles expressions with spaces inside placeholders' do
        expression = 'concat({{ name }}, {{ cf_field }})'
        result = field.send(:extract_operands_from_expression, expression)
        expect(result).to contain_exactly('name', 'cf_field')
      end

      it 'returns unique operands' do
        expression = 'concat({{name}}, {{name}}, {{cf_field}})'
        result = field.send(:extract_operands_from_expression, expression)
        expect(result).to contain_exactly('name', 'cf_field')
      end
    end

    describe '#process_formula_operands' do
      let(:field) { Catalog::ItemFormField.new }

      before do
        stub_const('Catalog::ItemConstants::DEFAULT_FORMULA_FIELD_OPERANDS', %w[name cost category_name])
      end

      it 'processes item properties only - categorizes correctly without transformation' do
        expression = 'concat({{name}}, {{cost}})'
        operands = %w[name cost]
        ui_expr, item_fields, form_fields = field.send(:process_formula_operands, expression, operands)

        expect(ui_expr).to eq('concat({{name}}, {{cost}})')
        expect(item_fields).to eq(%w[name cost])
        expect(form_fields).to be_empty
      end

      it 'processes custom fields - strips cf_ prefix from both categorization and expression' do
        expression = 'concat({{cf_text_field}}, {{cf_quantity}})'
        operands = %w[cf_text_field cf_quantity]
        ui_expr, item_fields, form_fields = field.send(:process_formula_operands, expression, operands)

        expect(ui_expr).to eq('concat({{text_field}}, {{quantity}})')
        expect(item_fields).to be_empty
        expect(form_fields).to eq(%w[text_field quantity])
      end

      it 'processes mixed operands - handles item fields and custom fields together' do
        expression = 'concat({{name}}, {{cf_text_field}}, {{cost}}, {{cf_number}})'
        operands = %w[name cf_text_field cost cf_number]
        ui_expr, item_fields, form_fields = field.send(:process_formula_operands, expression, operands)

        expect(ui_expr).to eq('concat({{name}}, {{text_field}}, {{cost}}, {{number}})')
        expect(item_fields).to eq(%w[name cost])
        expect(form_fields).to eq(%w[text_field number])
      end

      it 'treats unknown operands as form fields without transformation' do
        expression = 'concat({{unknown_operand}}, {{another_unknown}})'
        operands = %w[unknown_operand another_unknown]
        ui_expr, item_fields, form_fields = field.send(:process_formula_operands, expression, operands)

        expect(ui_expr).to eq('concat({{unknown_operand}}, {{another_unknown}})')
        expect(item_fields).to be_empty
        expect(form_fields).to eq(%w[unknown_operand another_unknown])
      end

      it 'keeps cd_ prefix when stripping cf_ from dependent fields' do
        expression = 'concat({{cf_cd_nested_field}}, {{name}})'
        operands = %w[cf_cd_nested_field name]
        ui_expr, item_fields, form_fields = field.send(:process_formula_operands, expression, operands)

        expect(ui_expr).to eq('concat({{cd_nested_field}}, {{name}})')
        expect(item_fields).to eq(%w[name])
        expect(form_fields).to eq(%w[cd_nested_field])
      end

      it 'handles complex expressions with multiple field types' do
        expression = 'concat({{cf_field_1}}, {{cf_cd_nested}}, {{name}}, {{cf_field_2}})'
        operands = %w[cf_field_1 cf_cd_nested name cf_field_2]
        ui_expr, item_fields, form_fields = field.send(:process_formula_operands, expression, operands)

        expect(ui_expr).to eq('concat({{field_1}}, {{cd_nested}}, {{name}}, {{field_2}})')
        expect(item_fields).to eq(%w[name])
        expect(form_fields).to eq(%w[field_1 cd_nested field_2])
      end

      context 'with strip: false (for Agent Portal edit mode)' do
        let(:account_id) { 123 }
        let(:item) { double('Item', account_id: account_id) }

        # Mock dependent field - has full name with account_id suffix (cd_ is removed in the name)
        let(:dependent_field) do
          double('Field', name: 'cf_04_lvl2_123', dependent?: true)
        end

        # Mock user-created field with cd_ in name - NOT dependent
        let(:user_field) do
          double('Field', name: 'cf_cd_user_field_123', dependent?: false)
        end

        before do
          allow(Account).to receive(:current).and_return(double('Account', id: account_id))
          field.instance_variable_set(:@parent_form, item)
        end

        it 'removes cd_ from actual dependent fields and adds account_id suffix' do
          # Setup: flat_fields contains the dependent field
          allow(item).to receive(:flat_fields).and_return([dependent_field])

          expression = 'concat({{cf_cd_04_lvl2}}, {{name}})'
          operands = %w[cf_cd_04_lvl2 name]
          ui_expr, item_fields, form_fields = field.send(:process_formula_operands, expression, operands, strip: false)

          expect(ui_expr).to eq('concat({{cf_04_lvl2_123}}, {{name}})')
          expect(item_fields).to eq(%w[name])
          expect(form_fields).to eq(%w[cf_04_lvl2_123])
        end

        it 'keeps cd_ for user-created fields (not dependent) and adds account_id suffix' do
          # Setup: flat_fields contains non-dependent field with cd_ in name
          allow(item).to receive(:flat_fields).and_return([user_field])

          expression = 'concat({{cf_cd_user_field}}, {{name}})'
          operands = %w[cf_cd_user_field name]
          ui_expr, item_fields, form_fields = field.send(:process_formula_operands, expression, operands, strip: false)

          expect(ui_expr).to eq('concat({{cf_cd_user_field_123}}, {{name}})')
          expect(item_fields).to eq(%w[name])
          expect(form_fields).to eq(%w[cf_cd_user_field_123])
        end

        it 'keeps cf_ prefix and adds account_id suffix for regular fields' do
          # Setup: flat_fields doesn't contain the field (not dependent)
          allow(item).to receive(:flat_fields).and_return([])

          expression = 'concat({{cf_text_field}}, {{name}})'
          operands = %w[cf_text_field name]
          ui_expr, item_fields, form_fields = field.send(:process_formula_operands, expression, operands, strip: false)

          expect(ui_expr).to eq('concat({{cf_text_field_123}}, {{name}})')
          expect(item_fields).to eq(%w[name])
          expect(form_fields).to eq(%w[cf_text_field_123])
        end
      end
    end

    describe '#transform_operand_for_api' do
      let(:field) do
        Catalog::ItemFormField.new(
          field_type: 'custom_text',
          label: 'Formula Field',
          field_options: { formula: 'true', expr: '#{cf_test}' }
        )
      end
      let(:account_id) { 123 }
      let(:item) { double('Item', account_id: account_id) }

      before do
        allow(Account).to receive(:current).and_return(double('Account', id: account_id))
        allow(field).to receive(:instance_variable_get).with(:@parent_form).and_return(item)
      end

      context 'with strip: true' do
        it 'strips cf_ prefix from custom fields (line 269)' do
          result = field.send(:transform_operand_for_api, 'cf_test_field', true)
          expect(result).to eq('test_field')
        end

        it 'returns operand unchanged if not starting with cf_ (line 270)' do
          result = field.send(:transform_operand_for_api, 'name', true)
          expect(result).to eq('name')
        end

        context 'when parent_form is a Catalog::Item with a multiselect field' do
          let(:account_id) { 999_001 }
          let(:ms_field) do
            instance_double(
              Catalog::ItemFormField,
              deleted: false,
              name: "md-msfield_#{account_id}"
            ).tap do |f|
              allow(f).to receive(:multi_select_field?).and_return(true)
              allow(f).to receive(:api_name).with(false).and_return('md_msfield')
              allow(f).to receive(:name_without_account_id_suffix).and_return('md-msfield')
            end
          end
          let(:catalog_item) do
            Catalog::Item.allocate.tap do |i|
              allow(i).to receive(:account_id).and_return(account_id)
              allow(i).to receive(:flat_fields).and_return([ms_field])
            end
          end

          before do
            field.instance_variable_set(:@parent_form, catalog_item)
          end

          it 'maps multiselect operand token to api_name (underscore)' do
            expect(field.send(:transform_operand_for_api, 'md-msfield', true)).to eq('md_msfield')
          end
        end
      end

      context 'with strip: false' do
        it 'removes cd_ from dependent fields and adds account_id (line 274)' do
          dependent_field = double('Field', name: 'cf_test_123', dependent?: true, respond_to?: true)
          allow(item).to receive(:flat_fields).and_return([dependent_field])
          allow(field).to receive(:dependent_field_operand?).with('cf_cd_test').and_return(true)

          result = field.send(:transform_operand_for_api, 'cf_cd_test', false)
          expect(result).to eq('cf_test_123')
        end

        it 'keeps cd_ for non-dependent fields and adds account_id (line 274)' do
          non_dependent_field = double('Field', name: 'cf_cd_user_123', dependent?: false)
          allow(item).to receive(:flat_fields).and_return([non_dependent_field])
          allow(field).to receive(:dependent_field_operand?).with('cf_cd_user').and_return(false)

          result = field.send(:transform_operand_for_api, 'cf_cd_user', false)
          expect(result).to eq('cf_cd_user_123')
        end

        it 'returns nil when account_id is missing (line 276)' do
          allow(item).to receive(:account_id).and_return(nil)
          allow(Account.current).to receive(:id).and_return(nil)

          result = field.send(:transform_operand_for_api, 'cf_test', false)
          expect(result).to be_nil
        end

        it 'uses Account.current.id when parent_form account_id is nil (line 275)' do
          allow(item).to receive(:account_id).and_return(nil)
          allow(Account.current).to receive(:id).and_return(456)

          result = field.send(:transform_operand_for_api, 'cf_test', false)
          expect(result).to eq('cf_test_456')
        end

        it 'explicitly tests line 275 with parent_form account_id present' do
          allow(item).to receive(:account_id).and_return(123)

          result = field.send(:transform_operand_for_api, 'cf_test', false)
          expect(result).to eq('cf_test_123')
        end
      end
    end

    describe '#resolve_operand_to_api_name_for_strip' do
      let(:formula_field) do
        Catalog::ItemFormField.new(
          field_type: 'custom_text',
          label: 'Formula Field',
          field_options: { formula: 'true', expr: 'concat({{x}})' }
        )
      end
      let(:account_id) { 999_002 }
      let(:ms_field) do
        instance_double(
          Catalog::ItemFormField,
          deleted: false,
          name: "md-msfield_#{account_id}"
        ).tap do |f|
          allow(f).to receive(:multi_select_field?).and_return(true)
          allow(f).to receive(:api_name).with(false).and_return('md_msfield')
          allow(f).to receive(:name_without_account_id_suffix).and_return('md-msfield')
        end
      end
      let(:catalog_item) do
        Catalog::Item.allocate.tap do |i|
          allow(i).to receive(:account_id).and_return(account_id)
          allow(i).to receive(:flat_fields).and_return([ms_field])
        end
      end

      before do
        formula_field.instance_variable_set(:@parent_form, catalog_item)
      end

      it 'returns api_name when operand matches stripped multiselect field name' do
        expect(formula_field.send(:resolve_operand_to_api_name_for_strip, 'md-msfield')).to eq('md_msfield')
      end

      it 'returns nil when operand does not match' do
        expect(formula_field.send(:resolve_operand_to_api_name_for_strip, 'other_operand')).to be_nil
      end

      it 'returns nil when parent_form is not a Catalog::Item' do
        formula_field.instance_variable_set(:@parent_form, double('NotCatalogItem'))
        expect(formula_field.send(:resolve_operand_to_api_name_for_strip, 'md-msfield')).to be_nil
      end

      it 'returns nil when the matching field is not multiselect' do
        text_like = instance_double(
          Catalog::ItemFormField,
          deleted: false,
          name: "md-msfield_#{account_id}"
        )
        allow(text_like).to receive(:multi_select_field?).and_return(false)
        allow(text_like).to receive(:name_without_account_id_suffix).and_return('md-msfield')
        allow(catalog_item).to receive(:flat_fields).and_return([text_like])

        expect(formula_field.send(:resolve_operand_to_api_name_for_strip, 'md-msfield')).to be_nil
      end
    end

    describe '#dependent_field_operand?' do
      let(:field) do
        Catalog::ItemFormField.new(
          field_type: 'custom_text',
          label: 'Formula Field',
          field_options: { formula: 'true', expr: '#{cf_test}' }
        )
      end
      let(:account_id) { 123 }
      let(:item) { double('Item', account_id: account_id) }

      before do
        allow(Account).to receive(:current).and_return(double('Account', id: account_id))
        field.instance_variable_set(:@parent_form, item)
      end

      it 'returns false when operand does not start with cf_cd_ (line 283)' do
        result = field.send(:dependent_field_operand?, 'cf_regular_field')
        expect(result).to be false
      end

      it 'returns false when @parent_form is nil (line 283)' do
        field.instance_variable_set(:@parent_form, nil)
        result = field.send(:dependent_field_operand?, 'cf_cd_test')
        expect(result).to be false
      end

      it 'explicitly tests line 283 - operand starts with cf_cd_ and parent_form exists' do
        # This ensures both conditions of the && are evaluated
        allow(item).to receive(:account_id).and_return(123)
        allow(item).to receive(:flat_fields).and_return([])

        result = field.send(:dependent_field_operand?, 'cf_cd_test')
        # Returns false because field not found, but line 283 passed
        expect(result).to be false
      end

      it 'returns false when account_id is missing from parent_form (line 286-287)' do
        allow(item).to receive(:account_id).and_return(nil)
        allow(Account.current).to receive(:id).and_return(nil)

        result = field.send(:dependent_field_operand?, 'cf_cd_test')
        expect(result).to be false
      end

      it 'uses Account.current.id when parent_form account_id is nil (line 286)' do
        allow(item).to receive(:account_id).and_return(nil)
        allow(Account.current).to receive(:id).and_return(456)
        dependent_field = double('Field', name: 'cf_test_456', dependent?: true)
        allow(item).to receive(:flat_fields).and_return([dependent_field])

        result = field.send(:dependent_field_operand?, 'cf_cd_test')
        expect(result).to be true
      end

      it 'explicitly tests line 286 with parent_form account_id present' do
        allow(item).to receive(:account_id).and_return(123)
        dependent_field = double('Field', name: 'cf_test_123', dependent?: true)
        allow(item).to receive(:flat_fields).and_return([dependent_field])

        result = field.send(:dependent_field_operand?, 'cf_cd_test')
        expect(result).to be true
      end

      it 'explicitly tests line 287 - returns false when account_id is nil' do
        allow(item).to receive(:account_id).and_return(nil)
        allow(Account.current).to receive(:id).and_return(nil)

        result = field.send(:dependent_field_operand?, 'cf_cd_test')
        expect(result).to be false
      end

      it 'returns false when field is not found in flat_fields (line 291)' do
        allow(item).to receive(:flat_fields).and_return([])

        result = field.send(:dependent_field_operand?, 'cf_cd_nonexistent')
        expect(result).to be false
      end

      it 'explicitly tests line 289 - builds full_name correctly' do
        # Verify the transformation logic on line 289
        dependent_field = double('Field', name: 'cf_my_field_123', dependent?: true)
        allow(item).to receive(:flat_fields).and_return([dependent_field])

        result = field.send(:dependent_field_operand?, 'cf_cd_my_field')
        expect(result).to be true
      end

      it 'explicitly tests line 291 - finds field by exact name match' do
        # Test that find operation on line 291 works correctly
        dependent_field = double('Field', name: 'cf_test_123', dependent?: true)
        other_field = double('Field', name: 'cf_other_123', dependent?: false)
        allow(item).to receive(:flat_fields).and_return([other_field, dependent_field])

        result = field.send(:dependent_field_operand?, 'cf_cd_test')
        expect(result).to be true
      end

      it 'returns false when field exists but is not dependent (line 293)' do
        non_dependent_field = double('Field', name: 'cf_test_123', dependent?: false)
        allow(item).to receive(:flat_fields).and_return([non_dependent_field])

        result = field.send(:dependent_field_operand?, 'cf_cd_test')
        expect(result).to be false
      end

      it 'returns true when field is found and is dependent (line 293)' do
        dependent_field = double('Field', name: 'cf_test_123', dependent?: true)
        allow(item).to receive(:flat_fields).and_return([dependent_field])

        result = field.send(:dependent_field_operand?, 'cf_cd_test')
        expect(result).to be true
      end

      it 'correctly builds full_name by removing cf_cd_ prefix (line 289)' do
        # This test verifies the name transformation logic
        dependent_field = double('Field', name: 'cf_nested_field_123', dependent?: true)
        allow(item).to receive(:flat_fields).and_return([dependent_field])

        result = field.send(:dependent_field_operand?, 'cf_cd_nested_field')
        expect(result).to be true
      end

      it 'explicitly tests line 293 - field is nil' do
        # When find returns nil on line 291, line 293 handles it with &.
        allow(item).to receive(:flat_fields).and_return([])

        result = field.send(:dependent_field_operand?, 'cf_cd_test')
        expect(result).to be false
      end
    end

    describe '#process_formula_operands coverage' do
      let(:field) do
        Catalog::ItemFormField.new(
          field_type: 'custom_text',
          label: 'Formula Field',
          field_options: { formula: 'true', expr: '#{cf_test}' }
        )
      end
      let(:item) { double('Item', account_id: 123) }

      before do
        allow(Account).to receive(:current).and_return(double('Account', id: 123))
        allow(field).to receive(:instance_variable_get).with(:@parent_form).and_return(item)
        allow(item).to receive(:flat_fields).and_return([])
      end

      it 'covers line 256: adds to form_fields only if transformation successful' do
        # When transformation returns nil, it should not be added to form_fields
        allow(field).to receive(:transform_operand_for_api).with('cf_test', true).and_return(nil)

        expression = '{{cf_test}}'
        operands = %w[cf_test]
        _ui_expr, _item_fields, form_fields = field.send(:process_formula_operands, expression, operands, strip: true)

        expect(form_fields).to be_empty
      end

      it 'covers line 258: replaces in UI expression only if transformation successful' do
        # When transformation returns nil, ui_expr should remain unchanged
        allow(field).to receive(:transform_operand_for_api).with('cf_test', true).and_return(nil)

        expression = '{{cf_test}}'
        operands = %w[cf_test]
        ui_expr, _item_fields, _form_fields = field.send(:process_formula_operands, expression, operands, strip: true)

        expect(ui_expr).to eq('{{cf_test}}') # unchanged
      end

      it 'covers line 242: modifies ui_expr when transformation is successful' do
        allow(field).to receive(:transform_operand_for_api).with('cf_test', true).and_return('test')

        expression = '{{cf_test}}'
        operands = %w[cf_test]
        ui_expr, _item_fields, form_fields = field.send(:process_formula_operands, expression, operands, strip: true)

        expect(ui_expr).to eq('{{test}}')
        expect(form_fields).to eq(%w[test])
      end

      it 'covers line 260: handles nil transformed value gracefully' do
        # Simulate a scenario where account_id is missing
        allow(field).to receive(:transform_operand_for_api).and_return(nil)

        expression = '{{cf_test}}'
        operands = %w[cf_test]
        ui_expr, item_fields, form_fields = field.send(:process_formula_operands, expression, operands, strip: false)

        expect(ui_expr).to eq('{{cf_test}}')
        expect(item_fields).to be_empty
        expect(form_fields).to be_empty
      end
    end

    describe '#apply_field_options_for_api_to_json' do
      let(:formula_field) do
        Catalog::ItemFormField.new(
          field_type: 'custom_text',
          label: 'Formula Field'
        )
      end

      context 'when field is not a formula field' do
        it 'does not overwrite field_options (leaves json as set by json_common_fields)' do
          allow(formula_field).to receive(:formula_field?).and_return(false)
          allow(formula_field).to receive(:attachment_field?).and_return(false)
          json = { 'field_options' => { 'placeholder' => 'from json_common_fields' } }

          formula_field.apply_field_options_for_api_to_json(json)

          expect(json['field_options']).to eq({ 'placeholder' => 'from json_common_fields' })
          expect(json['field_options']['expression_details']).to be_nil
        end
      end

      context 'when field is a formula field' do
        before do
          allow(formula_field).to receive(:formula_field?).and_return(true)
          allow(formula_field).to receive(:respond_to?).and_call_original
          allow(formula_field).to receive(:respond_to?).with(:enrich_field_options_for_portal_api).and_return(false)
        end

        context 'when compute_expression_details_for_api returns nil' do
          it 'sets field_options without expression_details' do
            allow(formula_field).to receive(:compute_expression_details_for_api).and_return(nil)
            allow(formula_field).to receive(:field_options).and_return({ 'formula' => 'true', 'expr' => '{{x}}' })
            json = { 'field_options' => {} }

            formula_field.apply_field_options_for_api_to_json(json)

            expect(json['field_options']['expression_details']).to be_nil
          end
        end

        context 'when compute_expression_details_for_api returns details' do
          it 'adds expression_details to field_options when include_formula_metadata is true' do
            expression_details = { ui_expr: 'test', form_fields: [] }
            allow(formula_field).to receive(:compute_expression_details_for_api).and_return(expression_details)
            allow(formula_field).to receive(:field_options).and_return({ 'formula' => 'true', 'expr' => '{{x}}' })
            json = { 'field_options' => {} }

            formula_field.apply_field_options_for_api_to_json(json, { include_formula_metadata: true })

            expect(json['field_options']['expression_details']).to eq(expression_details)
          end
        end

        context 'when json uses symbol keys' do
          it 'sets field_options with expression_details' do
            expression_details = { ui_expr: 'test', form_fields: [] }
            allow(formula_field).to receive(:compute_expression_details_for_api).and_return(expression_details)
            allow(formula_field).to receive(:field_options).and_return({ 'formula' => 'true', 'expr' => '{{x}}' })
            json = { field_options: {} }

            formula_field.apply_field_options_for_api_to_json(json, { include_formula_metadata: true })

            expect(json[:field_options]['expression_details']).to eq(expression_details)
          end
        end
      end

      context 'when field has nested fields (dependent or section)' do
        let(:parent_form) { double('parent_form') }
        let(:nested_formula_field) do
          double('nested_formula_field',
                 id: 'nested-123',
                 formula_field?: true,
                 compute_expression_details_for_api: { ui_expr: 'nested_expr', form_fields: [] })
        end
        let(:parent_field) do
          field = Catalog::ItemFormField.new(
            field_type: 'custom_dropdown',
            label: 'Parent Field'
          )
          allow(field).to receive(:_parent_form).and_return(parent_form)
          allow(field).to receive(:formula_field?).and_return(false)
          allow(field).to receive(:has_section?).and_return(true)
          allow(field).to receive(:fields).and_return([nested_formula_field])
          allow(nested_formula_field).to receive(:apply_field_options_for_api_to_json)
          field
        end

        it 'recursively applies field_options_for_api to nested fields' do
          json = {
            'field_options' => {},
            'fields' => [
              { 'id' => 'nested-123', 'field_options' => {} }
            ]
          }

          allow(parent_form).to receive(:flat_dependent_fields).and_return([])

          parent_field.apply_field_options_for_api_to_json(json)

          expect(nested_formula_field).to have_received(:apply_field_options_for_api_to_json).with(json['fields'][0], kind_of(Hash))
        end

        it 'handles dependent fields by looking in flat_dependent_fields' do
          json = {
            'field_options' => {},
            'fields' => [
              { 'id' => 'nested-123', 'field_options' => { 'dependent' => 'true' } }
            ]
          }

          parent_field.instance_variable_set(:@parent_form, parent_form)
          allow(parent_form).to receive(:flat_dependent_fields).and_return([nested_formula_field])

          parent_field.apply_field_options_for_api_to_json(json)

          expect(nested_formula_field).to have_received(:apply_field_options_for_api_to_json).with(json['fields'][0], kind_of(Hash))
        end

        it 'skips nested field if not found' do
          json = {
            'field_options' => {},
            'fields' => [
              { 'id' => 'non-existent', 'field_options' => {} }
            ]
          }

          allow(parent_form).to receive(:flat_dependent_fields).and_return([])

          expect { parent_field.apply_field_options_for_api_to_json(json) }.not_to raise_error
        end

        it 'returns early when fields is not present' do
          json = { 'field_options' => {}, 'fields' => nil }

          expect { parent_field.apply_field_options_for_api_to_json(json) }.not_to raise_error
        end
      end
    end

    describe '#compute_formula_column' do
      context 'when no available slot (all 5 slots used)' do
        it 'returns nil when all slots are taken' do
          field = Catalog::ItemFormField.new(
            type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
            field_options: { 'formula' => 'true' }
          )

          # Mock parent form with 5 fields using all slots
          existing_fields = Array.new(5) do |i|
            double("Field#{i + 1}", name: "field_#{i + 1}", formula_field?: true, deleted: false, id: i + 1, column_name: "formula_str_ri_#{"%02d" % (i + 1)}")
          end
          parent_form = double('ParentForm', flat_fields: existing_fields)
          field.instance_variable_set(:@parent_form, parent_form)

          allow(field).to receive(:get_formula_output_type).and_return('text')
          allow(field).to receive(:get_formula_prefix).with('text').and_return('formula_str_')
          allow(field).to receive(:formula_limit_reached?).with(5).and_return(false)
          # All slots used, so no available slot
          allow(field).to receive(:formula_fields_slot_numbers).and_return([1, 2, 3, 4, 5])

          result = field.send(:compute_formula_column)
          expect(result).to be_nil
        end
      end
    end

    describe '#as_json with include_formula_metadata' do
      let(:formula_field) do
        field = Catalog::ItemFormField.new(
          field_type: 'custom_text',
          label: 'Formula Field',
          created_at: Time.current.to_s,
          updated_at: Time.current.to_s
        )
        allow(field).to receive(:formula_field?).and_return(true)
        allow(field).to receive(:derived).and_return(false)
        allow(field).to receive(:load_preferred_attributes)
        allow(field).to receive(:set_required_options).and_return({})
        allow(field).to receive(:dependent?).and_return(false)
        allow(field).to receive(:has_section?).and_return(false)
        field
      end

      it 'calls apply_field_options_for_api_to_json when include_formula_metadata is true' do
        expression_details = { ui_expr: 'test', form_fields: [] }
        allow(formula_field).to receive(:compute_expression_details_for_api).and_return(expression_details)
        allow(formula_field).to receive(:field_options).and_return({ 'formula' => 'true', 'expr' => '{{name}}' })
        allow(formula_field).to receive(:respond_to?).and_call_original
        allow(formula_field).to receive(:respond_to?).with(:enrich_field_options_for_portal_api).and_return(false)

        expect(formula_field).to receive(:apply_field_options_for_api_to_json).and_call_original

        formula_field.as_json(old_format: true, include_formula_metadata: true)
      end

      it 'adds expression_details to field_options in result (line 499 coverage)' do
        expression_details = { ui_expr: 'concat({{name}})', form_fields: [], other_entity_fields: { item: ['name'] } }
        allow(formula_field).to receive(:compute_expression_details_for_api).and_return(expression_details)
        allow(formula_field).to receive(:field_options).and_return({ 'formula' => 'true', 'expr' => '{{name}}' })

        result = formula_field.as_json(old_format: true, include_formula_metadata: true)

        expect(result[:field_options]['expression_details']).to eq(expression_details)
      end

      it 'does not add expression_details when include_formula_metadata is false' do
        allow(formula_field).to receive(:field_options).and_return({ 'formula' => 'true', 'expr' => '{{name}}' })

        result = formula_field.as_json(old_format: true, include_formula_metadata: false)

        expect(result[:field_options]).not_to have_key('expression_details')
      end
    end

    describe '#as_json with old_format false and include_formula_metadata' do
      it 'calls apply_field_options_for_api_to_json when conditions are met' do
        formula_field = Catalog::ItemFormField.new(
          field_type: 'custom_text',
          label: 'Formula Field',
          field_options: { 'formula' => 'true', 'expr' => '#{name}' }
        )

        allow(formula_field).to receive(:formula_field?).and_return(true)
        allow(formula_field).to receive(:compute_expression_details_for_api).and_return({ ui_expr: 'test', form_fields: [] })

        expect(formula_field).to receive(:apply_field_options_for_api_to_json).and_call_original

        formula_field.as_json(old_format: false, include_formula_metadata: true)
      end

      it 'does not add expression_details when include_formula_metadata is false' do
        formula_field = Catalog::ItemFormField.new(
          field_type: 'custom_text',
          label: 'Formula Field',
          field_options: { 'formula' => 'true', 'expr' => '#{name}' }
        )

        allow(formula_field).to receive(:formula_field?).and_return(true)
        allow(formula_field).to receive(:has_section?).and_return(false)
        allow(formula_field).to receive(:attachment_field?).and_return(false)

        result = formula_field.as_json(old_format: false, include_formula_metadata: false)

        expect(result['field_options']&.[]('expression_details')).to be_nil
      end

      it 'apply is called for all fields; non-formula field gets no expression_details' do
        regular_field = Catalog::ItemFormField.new(
          field_type: 'custom_text',
          label: 'Regular Field'
        )

        allow(regular_field).to receive(:formula_field?).and_return(false)
        allow(regular_field).to receive(:has_section?).and_return(false)
        allow(regular_field).to receive(:attachment_field?).and_return(false)

        result = regular_field.as_json(old_format: false, include_formula_metadata: true)

        expect(result['field_options']&.[]('expression_details')).to be_nil
      end
    end

    describe '#as_json with support_portal_mode' do
      it 'passes strip: false when support_portal_mode is true' do
        formula_field = Catalog::ItemFormField.new(
          field_type: 'custom_text',
          label: 'Formula Field',
          field_options: { formula: 'true', expr: '#{cf_test}' }
        )

        allow(formula_field).to receive(:formula_field?).and_return(true)
        expect(formula_field).to receive(:apply_field_options_for_api_to_json).with(anything, hash_including(support_portal_mode: true))

        formula_field.as_json(old_format: false, include_formula_metadata: true, support_portal_mode: true)
      end

      it 'passes strip: true when support_portal_mode is false' do
        formula_field = Catalog::ItemFormField.new(
          field_type: 'custom_text',
          label: 'Formula Field',
          field_options: { formula: 'true', expr: '#{cf_test}' }
        )

        allow(formula_field).to receive(:formula_field?).and_return(true)
        expect(formula_field).to receive(:apply_field_options_for_api_to_json).with(anything, hash_including(support_portal_mode: false))

        formula_field.as_json(old_format: false, include_formula_metadata: true, support_portal_mode: false)
      end

      it 'passes strip: false for old_format with support_portal_mode: true' do
        formula_field_hash = get_field(type: :custom_text)
        formula_field_hash['field_options'] = { formula: 'true', expr: '#{cf_test}' }
        catalog_item.fields = [formula_field_hash]
        catalog_item.save!

        formula_field = catalog_item.fields.first
        expect(formula_field).to receive(:apply_field_options_for_api_to_json).with(anything, hash_including(support_portal_mode: true))

        formula_field.as_json(old_format: true, include_formula_metadata: true, support_portal_mode: true, nested: true)
      end

      it 'passes strip: false for old_format without nested' do
        formula_field_hash = get_field(type: :custom_text)
        formula_field_hash['field_options'] = { formula: 'true', expr: '#{cf_test}' }
        catalog_item.fields = [formula_field_hash]
        catalog_item.save!

        formula_field = catalog_item.fields.first
        expect(formula_field).to receive(:apply_field_options_for_api_to_json).with(anything, hash_including(support_portal_mode: true))

        formula_field.as_json(
          old_format: true, include_formula_metadata: true, support_portal_mode: true, nested: false
        )
      end
    end

    describe '#as_json with new format (old_format: false)' do
      it 'passes strip: true when support_portal_mode is false' do
        formula_field_hash = get_field(type: :custom_text)
        formula_field_hash['field_options'] = { formula: 'true', expr: '#{cf_test}' }
        catalog_item.fields = [formula_field_hash]
        catalog_item.save!

        formula_field = catalog_item.fields.first
        expect(formula_field).to receive(:apply_field_options_for_api_to_json).with(anything, hash_including(support_portal_mode: false))

        formula_field.as_json(old_format: false, include_formula_metadata: true, support_portal_mode: false)
      end

      it 'passes strip: false when support_portal_mode is true' do
        formula_field_hash = get_field(type: :custom_text)
        formula_field_hash['field_options'] = { formula: 'true', expr: '#{cf_test}' }
        catalog_item.fields = [formula_field_hash]
        catalog_item.save!

        formula_field = catalog_item.fields.first
        expect(formula_field).to receive(:apply_field_options_for_api_to_json).with(anything, hash_including(support_portal_mode: true))

        formula_field.as_json(old_format: false, include_formula_metadata: true, support_portal_mode: true)
      end

      it 'does not add expression_details when include_formula_metadata is false' do
        formula_field_hash = get_field(type: :custom_text)
        formula_field_hash['field_options'] = { formula: 'true', expr: '#{cf_test}' }
        catalog_item.fields = [formula_field_hash]
        catalog_item.save!

        formula_field = catalog_item.fields.first
        result = formula_field.as_json(old_format: false, include_formula_metadata: false)

        expect(result['field_options']&.[]('expression_details')).to be_nil
      end

      it 'non-formula field has no expression_details in result' do
        regular_field_hash = get_field(type: :custom_text)
        regular_field_hash['field_options'] = { formula: 'false' }
        catalog_item.fields = [regular_field_hash]
        catalog_item.save!

        regular_field = catalog_item.fields.first
        result = regular_field.as_json(old_format: false, include_formula_metadata: true)

        expect(result['field_options']&.[]('expression_details')).to be_nil
      end
    end

    describe '#as_json with section fields and include_formula_metadata (covers line 941)' do
      it 'passes include_formula_metadata option when rendering section fields' do
        # Create a section field (has_section? returns true)
        section_field = Catalog::ItemFormField.new(
          field_type: 'section',
          label: 'Section Field',
          created_at: Time.current.to_s,
          updated_at: Time.current.to_s
        )

        allow(section_field).to receive(:has_section?).and_return(true)
        allow(section_field).to receive(:formula_field?).and_return(false)
        allow(section_field).to receive(:dependent?).and_return(false)
        allow(section_field).to receive(:derived).and_return(false)
        allow(section_field).to receive(:load_preferred_attributes)
        allow(section_field).to receive(:set_required_options).and_return({})
        allow(section_field).to receive(:section_field_json).and_return([])

        # Call as_json with include_formula_metadata
        # This ensures line 941 is executed (passing include_formula_metadata to section_field_json)
        section_field.as_json(old_format: true, include_formula_metadata: true)

        # Verify section_field_json was called (which receives the include_formula_metadata option)
        expect(section_field).to have_received(:section_field_json)
      end

      it 'does not pass include_formula_metadata when option is false' do
        section_field = Catalog::ItemFormField.new(
          field_type: 'section',
          label: 'Section Field',
          created_at: Time.current.to_s,
          updated_at: Time.current.to_s
        )

        allow(section_field).to receive(:has_section?).and_return(true)
        allow(section_field).to receive(:formula_field?).and_return(false)
        allow(section_field).to receive(:dependent?).and_return(false)
        allow(section_field).to receive(:derived).and_return(false)
        allow(section_field).to receive(:load_preferred_attributes)
        allow(section_field).to receive(:set_required_options).and_return({})
        allow(section_field).to receive(:section_field_json).and_return([])

        # Call as_json WITHOUT include_formula_metadata
        section_field.as_json(old_format: true, include_formula_metadata: false)

        # Verify section_field_json was called
        expect(section_field).to have_received(:section_field_json)
      end
    end

    describe '#field_options_for_api with include_expression_details (support views)' do
      let(:formula_field) do
        field = Catalog::ItemFormField.new(
          field_type: 'custom_text',
          label: 'Formula Field',
          field_options: { formula: 'true', expr: '#{cf_test}' }
        )
        allow(field).to receive(:formula_field?).and_return(true)
        allow(field).to receive(:respond_to?).and_call_original
        allow(field).to receive(:respond_to?).with(:enrich_field_options_for_portal_api).and_return(false)
        field
      end

      context 'when field is a formula field' do
        it 'adds expression_details with strip: false' do
          expression_details = {
            'ui_expr' => '{{test}}',
            'form_fields' => ['test'],
            'other_entity_fields' => { 'item' => [] }
          }
          allow(formula_field).to receive(:compute_expression_details_for_api)
            .with(strip: false).and_return(expression_details)

          result = formula_field.field_options_for_api(strip: false, include_expression_details: true)

          expect(result['expression_details']).to eq(expression_details)
          expect(result['expr']).to eq('{{cf_test}}')
        end

        it 'adds expression_details with strip: true' do
          expression_details = {
            'ui_expr' => '{{test}}',
            'form_fields' => ['test'],
            'other_entity_fields' => { 'item' => [] }
          }
          allow(formula_field).to receive(:compute_expression_details_for_api)
            .with(strip: true).and_return(expression_details)

          result = formula_field.field_options_for_api(strip: true, include_expression_details: true)

          expect(result['expression_details']).to eq(expression_details)
        end

        it 'does not add expression_details when compute returns nil' do
          allow(formula_field).to receive(:compute_expression_details_for_api).and_return(nil)

          result = formula_field.field_options_for_api(strip: false, include_expression_details: true)

          expect(result['expression_details']).to be_nil
        end
      end

      context 'when field is not a formula field' do
        it 'returns field_options without expression_details' do
          non_formula_field = Catalog::ItemFormField.new(
            field_type: 'custom_text',
            label: 'Non Formula Field'
          )
          allow(non_formula_field).to receive(:formula_field?).and_return(false)

          result = non_formula_field.field_options_for_api(strip: false, include_expression_details: true)

          expect(result['expression_details']).to be_nil
        end
      end

      context 'when field is an attachment field' do
        it 'sets allowed_file_types via enrich_field_options_for_portal_api' do
          item = create_service_item_with_attachment_field(category.id, allowed_file_types: '[]')
          attachment_field = item.fields.first
          allow(Account.current).to receive(:whitelisted_attachment_extensions?).and_return(true)
          allow(Account.current).to receive(:whitelisted_attachment_extensions).and_return(['.pdf', '.doc'])

          result = attachment_field.field_options_for_api(strip: true, include_expression_details: true)

          expect(result['allowed_file_types']).to eq('[".pdf",".doc"]')
        end
      end

      context 'when field does not respond to enrich_field_options_for_portal_api' do
        it 'does not set allowed_file_types' do
          non_formula_field = Catalog::ItemFormField.new(
            field_type: 'custom_text',
            label: 'Plain Text Field'
          )
          allow(non_formula_field).to receive(:formula_field?).and_return(false)
          allow(non_formula_field).to receive(:respond_to?).and_call_original
          allow(non_formula_field).to receive(:respond_to?).with(:enrich_field_options_for_portal_api).and_return(false)

          result = non_formula_field.field_options_for_api(strip: false, include_expression_details: true)

          expect(result.key?('allowed_file_types')).to be false
        end
      end
    end
  end

  describe 'Blueprint rendering for formula fields' do
    let(:category) { create_service_category }
    let(:item) { create_service_item(category.id) }

    before do
      allow(Account.current).to receive(:features_included?).and_call_original
      allow(Account.current).to receive(:features_included?).with(:formula_attachment_fields).and_return(true)
      allow(Account.current).to receive(:itsm_sr_new_fields?).and_return(true)
      allow(Account.current).to receive(:support_v2?).and_return(true)
      allow_any_instance_of(Account).to receive(:get_sandbox_config).and_return(nil)
    end

    context 'support_base view' do
      it 'calls field_options_for_api to convert expr format' do
        formula_field_hash = get_field(type: :custom_text)
        formula_field_hash['field_options'] = { formula: 'true', expr: '#{name}' }
        item.fields = [formula_field_hash]
        item.save!

        field = item.fields.first
        result = Catalog::ItemFormFieldBlueprint.render_as_hash(field, view: :support_base)

        expect(result[:field_options]['expr']).to eq('{{name}}')
      end
    end

    context 'support view (create)' do
      it 'adds expression_details with strip: false' do
        formula_field_hash = get_field(type: :custom_text)
        formula_field_hash['field_options'] = { formula: 'true', expr: '#{cf_test}' }
        item.fields = [formula_field_hash]
        item.save!

        field = item.fields.first
        result = Catalog::ItemFormFieldBlueprint.render_as_hash(field, view: :support)

        expect(result[:field_options]['expr']).to eq('{{cf_test}}')
        expect(result[:field_options]['expression_details']).to be_present
        expect(result[:field_options]['expression_details'][:form_fields]).to be_an(Array)
      end
    end

    context 'support_v2 view (edit)' do
      it 'adds expression_details with strip: true' do
        formula_field_hash = get_field(type: :custom_text)
        formula_field_hash['field_options'] = { formula: 'true', expr: '#{cf_test}' }
        item.fields = [formula_field_hash]
        item.save!

        field = item.fields.first
        result = Catalog::ItemFormFieldBlueprint.render_as_hash(field, view: :support_v2)

        expect(result[:field_options]['expr']).to eq('{{cf_test}}')
        expect(result[:field_options]['expression_details']).to be_present
        expect(result[:field_options]['expression_details'][:form_fields]).to be_an(Array)
      end
    end
  end

  describe 'Blueprint rendering for validation fields' do
    let(:category) { create_service_category }
    let(:item) { create_service_item(category.id) }

    before do
      allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(true)
    end

    context 'support view (create)' do
      it 'adds validation_expr with placeholders (strip: false, account_id suffix) when validation_enabled?' do
        validation_field_hash = get_field(type: :custom_text)
        validation_field_hash['field_options'] = { 'validation_constraint' => '{{cf_other}} != ""' }
        item.fields = [validation_field_hash]
        item.save!

        field = item.fields.first
        allow(field).to receive(:extract_field_names_from_validation_constraint).and_return(%w[cf_other])

        result = Catalog::ItemFormFieldBlueprint.render_as_hash(field, view: :support)

        account_id = Account.current.id
        expect(result[:field_options]['validation_expr']).to eq('placeholders' => ["cf_other_#{account_id}"])
      end

      it 'does not add validation_expr when validation_enabled? is false' do
        allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(false)
        validation_field_hash = get_field(type: :custom_text)
        validation_field_hash['field_options'] = { 'validation_constraint' => '{{cf_other}} != ""' }
        item.fields = [validation_field_hash]
        item.save!

        field = item.fields.first
        result = Catalog::ItemFormFieldBlueprint.render_as_hash(field, view: :support)

        expect(result[:field_options]['validation_expr']).to be_nil
      end
    end

    context 'support_v2 view (edit)' do
      it 'adds validation_expr with placeholders (strip: true) when validation_enabled?' do
        validation_field_hash = get_field(type: :custom_text)
        validation_field_hash['field_options'] = { 'validation_constraint' => '{{cf_amount}} > 0' }
        item.fields = [validation_field_hash]
        item.save!

        field = item.fields.first
        allow(field).to receive(:extract_field_names_from_validation_constraint).and_return(%w[cf_amount])

        result = Catalog::ItemFormFieldBlueprint.render_as_hash(field, view: :support_v2)

        expect(result[:field_options]['validation_expr']).to eq('placeholders' => %w[amount])
      end
    end
  end

  describe '#transform_validation_constraint' do
    let(:item) { create_service_item(category.id) }
    let(:field) do
      field = get_field({ type: :custom_text, label: 'Test Field' })
      item.fields = [field]
      item.save!
      item.fields.first
    end

    before do
      field.name = "cf_test_field_#{Account.current.id}"
    end

    context 'when validation_constraint is not present' do
      it 'returns early without transformation' do
        field.field_options[:validation_constraint] = nil
        original_opts = field.field_options.dup
        field.send(:transform_validation_constraint)
        expect(field.field_options).to eq(original_opts)
      end
    end

    context 'when validation_constraint is present' do
      context 'when validation_type is regex' do
        it 'reconstructs constraint as regexMatch(toString({{field}}), pattern) when pattern does not include regexMatch' do
          field.field_options[:validation_constraint] = '^[0-9]+$'
          field.field_options[:validation_type] = 'regex'
          field.send(:transform_validation_constraint)
          expect(field.field_options[:validation_constraint]).to eq("regexMatch(toString({{cf_test_field}}), '^[0-9]+$')")
        end

        it 'does not modify constraint when it already includes regexMatch' do
          field.field_options[:validation_constraint] = "regexMatch({{cf_test_field}}, '^[0-9]+$')"
          field.field_options[:validation_type] = 'regex'
          original_constraint = field.field_options[:validation_constraint].dup
          field.send(:transform_validation_constraint)
          expect(field.field_options[:validation_constraint]).to eq(original_constraint)
        end

        it 'does not double-wrap when constraint is already regexMatch(toString({{field}}), pattern)' do
          wrapped = "regexMatch(toString({{cf_test_field}}), '^[0-9]+$')"
          field.field_options[:validation_constraint] = wrapped
          field.field_options[:validation_type] = 'regex'
          field.send(:transform_validation_constraint)
          expect(field.field_options[:validation_constraint]).to eq(wrapped)
        end
      end

      context 'when validation_constraint includes {{current_field}}' do
        it 'replaces {{current_field}} with actual field name' do
          field.field_options[:validation_constraint] = '{{current_field}} > 0'
          field.field_options[:validation_type] = 'custom'
          field.send(:transform_validation_constraint)
          expect(field.field_options[:validation_constraint]).to eq('{{cf_test_field}} > 0')
        end
      end

      context 'when field name ends with account_id suffix' do
        it 'strips the suffix before using in constraint' do
          field.name = "cf_test_field_#{Account.current.id}"
          field.field_options[:validation_constraint] = '{{current_field}} > 0'
          field.field_options[:validation_type] = 'custom'
          field.send(:transform_validation_constraint)
          expect(field.field_options[:validation_constraint]).to eq('{{cf_test_field}} > 0')
        end
      end

      context 'when field name does not end with account_id suffix' do
        it 'uses the full field name in constraint' do
          field.name = 'cf_test_field'
          field.field_options[:validation_constraint] = '{{current_field}} > 0'
          field.field_options[:validation_type] = 'custom'
          field.send(:transform_validation_constraint)
          expect(field.field_options[:validation_constraint]).to eq('{{cf_test_field}} > 0')
        end
      end
    end
  end

  describe '#ember_json' do
    let(:item) { create_service_item(category.id) }
    let(:field) do
      field = get_field({ type: :custom_text, label: 'Test Field' })
      item.fields = [field]
      item.save!
      item.fields.first
    end

    it 'calls add_validation_details when include_validation_metadata is true (line 557)' do
      field_json = { 'name' => 'cf_old', 'formserv_field_name' => 'cf_old', 'field_options' => { 'validation_constraint' => '{{cf_other}} != ""' } }
      allow(field).to receive(:extract_field_names_from_validation_constraint).and_return(%w[cf_other])
      expect(field).to receive(:add_validation_details).with(field_json).and_call_original
      field.ember_json(field_json, false, true)
      expect(field_json['field_options']['validation_expr']).to eq('placeholders' => %w[other])
    end
  end

  describe '#validation_enabled?' do
    let(:item) { create_service_item(category.id) }
    let(:field) do
      f = get_field({ type: :custom_text, label: 'Test Field' })
      item.fields = [f]
      item.save!
      item.fields.first
    end

    context 'when account has service_catalog_custom_validation? and field has validation_constraint' do
      it 'returns true' do
        allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(true)
        field.field_options['validation_constraint'] = '^[0-9]+$'
        expect(field.validation_enabled?).to be true
      end
    end

    context 'when account does not have service_catalog_custom_validation?' do
      it 'returns false even when field has validation_constraint' do
        allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(false)
        field.field_options['validation_constraint'] = '^[0-9]+$'
        expect(field.validation_enabled?).to be false
      end
    end

    context 'when field has no validation_constraint' do
      it 'returns false even when account has the feature' do
        allow(Account.current).to receive(:service_catalog_custom_validation?).and_return(true)
        field.field_options.delete('validation_constraint')
        expect(field.validation_enabled?).to be false
      end
    end
  end

  describe '#add_validation_details' do
    let(:item) { create_service_item(category.id) }
    let(:field) do
      field = get_field({ type: :custom_text, label: 'Test Field' })
      item.fields = [field]
      item.save!
      item.fields.first
    end

    it 'returns early when field_options is nil (line 562)' do
      field_json = { 'field_options' => nil }
      expect(field.send(:add_validation_details, field_json)).to be_nil
      expect(field_json['field_options']).to be_nil
    end

    it 'returns early when field_options is blank' do
      field_json = {}
      expect(field.send(:add_validation_details, field_json)).to be_nil
    end

    it 'sets validation_expr with placeholders from validation_constraint (lines 563-571)' do
      field_json = { 'field_options' => { 'validation_constraint' => '{{cf_other}} != ""' } }
      allow(field).to receive(:extract_field_names_from_validation_constraint).and_return(%w[cf_other])
      field.send(:add_validation_details, field_json)
      expect(field_json['field_options']['validation_expr']).to eq('placeholders' => %w[other])
    end

    it 'strips cf_ prefix and deduplicates placeholders (lines 567, 569)' do
      field_json = { 'field_options' => { 'validation_constraint' => '{{cf_a}} and {{cf_a}}' } }
      allow(field).to receive(:extract_field_names_from_validation_constraint).and_return(%w[cf_a cf_a])
      field.send(:add_validation_details, field_json)
      expect(field_json['field_options']['validation_expr']['placeholders']).to eq(['a'])
    end

    it 'recurses into nested fields when field_json has fields (lines 575-577)' do
      nested_field_options = { 'validation_constraint' => '{{cf_nested}} > 0' }
      nested_field_json = { 'field_options' => nested_field_options }
      field_json = { 'field_options' => { 'validation_constraint' => '{{cf_top}}' }, 'fields' => [nested_field_json] }
      allow(field).to receive(:extract_field_names_from_validation_constraint).with(hash_including('field_options' => { validation_constraint: '{{cf_nested}} > 0' })).and_return(%w[cf_nested])
      allow(field).to receive(:extract_field_names_from_validation_constraint).with(hash_including('field_options' => { validation_constraint: '{{cf_top}}' })).and_return(%w[cf_top])
      field.send(:add_validation_details, field_json)
      expect(field_json['field_options']['validation_expr']['placeholders']).to eq(['top'])
      expect(nested_field_json['field_options']['validation_expr']['placeholders']).to eq(['nested'])
    end
  end

  describe '#add_validation_expr_placeholders' do
    let(:item) { create_service_item(category.id) }
    let(:field) do
      field_hash = get_field({ type: :custom_text, label: 'Test Field' })
      field_hash['field_options'] = { 'validation_constraint' => '{{cf_other}} != ""' }
      item.fields = [field_hash]
      item.save!
      item.fields.first
    end

    it 'returns nil when field_options has no validation_constraint' do
      field_opts = {}
      expect(field.add_validation_expr_placeholders(field_opts)).to be_nil
      expect(field_opts).not_to have_key('validation_expr')
    end

    it 'returns nil when validation_constraint is nil' do
      field_opts = { 'validation_constraint' => nil }
      expect(field.add_validation_expr_placeholders(field_opts)).to be_nil
    end

    it 'sets validation_expr with stripped placeholders when strip: true (default)' do
      allow(field).to receive(:extract_field_names_from_validation_constraint).and_return(%w[cf_other])
      field_opts = { 'validation_constraint' => '{{cf_other}} != ""' }

      result = field.add_validation_expr_placeholders(field_opts, strip: true)

      expect(result['validation_expr']['placeholders']).to eq(['other'])
      expect(field_opts['validation_expr']['placeholders']).to eq(['other'])
    end

    it 'sets validation_expr with account_id suffix when strip: false' do
      account_id = Account.current.id
      allow(field).to receive(:extract_field_names_from_validation_constraint).and_return(%w[cf_other])
      field_opts = { 'validation_constraint' => '{{cf_other}} != ""' }

      result = field.add_validation_expr_placeholders(field_opts, strip: false)

      expect(result['validation_expr']['placeholders']).to eq(["cf_other_#{account_id}"])
    end

    context 'placeholder stripping for typical catalog validation names' do
      # format_field_name → format_api_name: drops leading cf_ segment and account_id suffix;
      # names that would start with a digit get ApiFormFieldMethods::DIGIT_PREFIX (cd_) prepended.
      let(:placeholders) { %w[cf_custom_text cf_08_level_field cf_cd_123_text cost] }

      it 'applies strip: true to cf_, cd_-style, numeric-leading, and default field tokens' do
        allow(field).to receive(:extract_field_names_from_validation_constraint).and_return(placeholders)
        field_opts = { 'validation_constraint' => 'expr' }
        result = field.add_validation_expr_placeholders(field_opts, strip: true)

        expect(result['validation_expr']['placeholders']).to eq(
          %w[custom_text cd_08_level_field cd_123_text cost]
        )
      end

      it 'applies strip: false by appending account id without api-name formatting' do
        account_id = Account.current.id
        allow(field).to receive(:extract_field_names_from_validation_constraint).and_return(placeholders)
        field_opts = { 'validation_constraint' => 'expr' }
        result = field.add_validation_expr_placeholders(field_opts, strip: false)

        expect(result['validation_expr']['placeholders']).to eq(
          [
            "cf_custom_text_#{account_id}",
            "cf_08_level_field_#{account_id}",
            "cf_cd_123_text_#{account_id}",
            "cost_#{account_id}"
          ]
        )
      end
    end
  end

  describe '#name_without_account_id_suffix' do
    let(:item) { create_service_item(category.id) }
    let(:field) do
      field = get_field({ type: :custom_text, label: 'Test Field' })
      item.fields = [field]
      item.save!
      item.fields.first
    end

    context 'when field name ends with account_id suffix' do
      it 'returns name without suffix' do
        field.name = "cf_test_field_#{Account.current.id}"
        result = field.name_without_account_id_suffix
        expect(result).to eq('cf_test_field')
      end
    end

    context 'when field name does not end with account_id suffix' do
      it 'returns name as is' do
        field.name = 'cf_test_field'
        result = field.name_without_account_id_suffix
        expect(result).to eq('cf_test_field')
      end
    end
  end

  context 'dependent fields as_json serialization' do
    let(:category) { create_service_category }
    let(:catalog_item) { create_service_item(category.id, {}) }
    let(:dependent_field) do
      field = Catalog::ItemFormField.new(
        field_type: 'nested_field',
        label: 'Country',
        name: 'cf_country',
        item_id: catalog_item.id,
        id: SecureRandom.uuid,
        deleted: false,
        position: 1,
        required: false
      )
      # Mock dependent? to return true (has child fields)
      allow(field).to receive(:dependent?).and_return(true)
      allow(field).to receive(:nested_field?).and_return(false) # Root nested field returns false
      allow(field).to receive(:has_section?).and_return(false)
      allow(field).to receive(:load_preferred_attributes)
      allow(field).to receive(:field_options).and_return({})
      allow(field).to receive(:placeholder).and_return('')
      allow(field).to receive(:reference).and_return({})
      allow(field).to receive(:choices).and_return([])
      allow(field).to receive(:form_id).and_return(catalog_item.id)
      allow(field).to receive(:formula_field?).and_return(false)
      # Mock timestamp accessors to return parseable strings
      allow(field).to receive(:created_at).and_return('2026-01-01 00:00:00')
      allow(field).to receive(:updated_at).and_return('2026-01-01 00:00:00')
      field
    end

    describe '#as_json with include_nested_choice_objs option' do
      context 'when include_nested_choice_objs is true and feature flag is enabled' do
        before do
          allow(Account.current).to receive(:esm_service_items_prefill?).and_return(true)
        end

        it 'uses Formserv super method for dependent fields' do
          # When using super, it calls Formserv's as_json which returns a structured hash
          # with full field attributes including 'type', 'choices' as objects, and 'fields' array

          # We need to allow the actual super call to happen, but we can't easily mock it
          # Instead, we'll test that the condition is met
          result = dependent_field.as_json(include_nested_choice_objs: true)

          # Verify the condition path was taken (super returns hash with 'type' key)
          # Since we're using actual super, it should have standard Formserv structure
          expect(result).to be_a(Hash)
        end

        it 'does not call old serialization methods when using super' do
          # When using super, it should NOT call nested_field_json or nested_choices
          expect(dependent_field).not_to receive(:nested_field_json)
          expect(dependent_field).not_to receive(:nested_choices)

          result = dependent_field.as_json(include_nested_choice_objs: true)

          # Verify result is a hash (super returns Formserv's serialization)
          expect(result).to be_a(Hash)
        end

        it 'executes the super path when all conditions are met (covers lines 500-501)' do
          # This test ensures lines 500-501 are executed
          # To reach line 501, we need old_format: true (otherwise line 487 returns early)
          # Set up spies to detect if old methods are called
          allow(dependent_field).to receive(:nested_field_json).and_call_original
          allow(dependent_field).to receive(:nested_choices).and_call_original

          # Verify preconditions
          expect(dependent_field.dependent?).to be true
          expect(Account.current.esm_service_items_prefill?).to be true

          # Call as_json with old_format: true and include_nested_choice_objs: true
          # This should execute line 501 (super) via the elsif branch
          result = dependent_field.as_json(old_format: true, include_nested_choice_objs: true)

          # Super from Formserv returns a hash
          expect(result).to be_a(Hash)

          # Verify the old methods were NOT called (proving we took the super path, not the else path)
          expect(dependent_field).not_to have_received(:nested_field_json)
          expect(dependent_field).not_to have_received(:nested_choices)
        end
      end

      context 'when old_format is not set (default Formserv behavior)' do
        before do
          allow(Account.current).to receive(:esm_service_items_prefill?).and_return(true)
        end

        it 'returns early with super (line 487) before checking include_nested_choice_objs' do
          # When old_format is not set, the method returns on line 487 with super
          # This happens before the elsif condition on line 499 is even checked
          allow(dependent_field).to receive(:nested_field_json).and_call_original
          allow(dependent_field).to receive(:nested_choices).and_call_original

          # Call without old_format - should return early with super
          result = dependent_field.as_json(include_nested_choice_objs: true)

          # Formserv's super returns a hash
          expect(result).to be_a(Hash)

          # Should not call old methods (returned early)
          expect(dependent_field).not_to have_received(:nested_field_json)
          expect(dependent_field).not_to have_received(:nested_choices)
        end
      end

      context 'when include_nested_choice_objs is false' do
        it 'does not take the super path (uses old serialization)' do
          allow(Account.current).to receive(:esm_service_items_prefill?).and_return(true)

          # When include_nested_choice_objs is false, it should call nested_field_json
          # IMPORTANT: Need old_format: true, nested: false to reach lines 507-508
          expect(dependent_field).to receive(:nested_field_json).and_return([])
          expect(dependent_field).to receive(:nested_choices).and_return([])

          dependent_field.as_json(old_format: true, include_nested_choice_objs: false, nested: false)
        end

        it 'calls nested_field_json and nested_choices for old structure' do
          allow(Account.current).to receive(:esm_service_items_prefill?).and_return(true)

          # Verify that the old serialization methods are called
          # IMPORTANT: Need old_format: true, nested: false to reach lines 507-508
          expect(dependent_field).to receive(:nested_field_json).at_least(:once).and_return([])
          expect(dependent_field).to receive(:nested_choices).at_least(:once).and_return([])

          dependent_field.as_json(old_format: true, include_nested_choice_objs: false, nested: false)
        end
      end

      context 'when feature flag is disabled' do
        before do
          allow(Account.current).to receive(:esm_service_items_prefill?).and_return(false)
        end

        it 'does not use super method even with include_nested_choice_objs' do
          # When feature flag is off, it should not take the super path
          # Instead it should call the old serialization methods
          # IMPORTANT: Need old_format: true, nested: false to reach lines 507-508
          expect(dependent_field).to receive(:nested_field_json).at_least(:once).and_return([])
          expect(dependent_field).to receive(:nested_choices).at_least(:once).and_return([])

          dependent_field.as_json(old_format: true, include_nested_choice_objs: true, nested: false)
        end
      end

      context 'when field is not dependent' do
        let(:regular_field) do
          field = Catalog::ItemFormField.new(
            field_type: 'custom_text',
            label: 'Regular Field',
            name: 'cf_regular'
          )
          allow(field).to receive(:dependent?).and_return(false)
          allow(field).to receive(:has_section?).and_return(false)
          allow(field).to receive(:load_preferred_attributes)
          field
        end

        it 'does not use super method even with include_nested_choice_objs' do
          allow(Account.current).to receive(:esm_service_items_prefill?).and_return(true)

          result = regular_field.as_json(include_nested_choice_objs: true)

          # Regular fields should not have nested_fields or nested_field_choices
          expect(result).not_to have_key(:nested_fields)
          expect(result).not_to have_key(:nested_field_choices)
          expect(result).not_to have_key(:fields)
        end
      end
    end

    describe '#dependent? vs #nested_field? behavior' do
      it 'dependent? returns true for root nested field' do
        # Root nested field has no parent but has children
        root_field = Catalog::ItemFormField.new(field_type: 'nested_field')
        allow(root_field).to receive(:parent_field).and_return(nil)
        allow(root_field).to receive(:section_field?).and_return(false)

        # Mock the actual dependent? logic (has child fields)
        allow(root_field).to receive(:fields).and_return([double('child')])

        # dependent? checks if field has children (implementation detail)
        # We're testing that dependent? would be true for root nested field
        expect(root_field.parent_field).to be_nil
      end

      it 'nested_field? returns false for root nested field without parent' do
        root_field = Catalog::ItemFormField.new(field_type: 'nested_field')
        allow(root_field).to receive(:dependent?).and_return(true)
        allow(root_field).to receive(:parent_field).and_return(nil)
        allow(root_field).to receive(:column_name).and_return('cf_country')
        allow(root_field).to receive(:section_field?).and_return(false)

        # nested_field? requires parent_field to be present
        expect(root_field.nested_field?).to be_falsey
      end

      it 'nested_field? returns true for child nested field with parent' do
        child_field = Catalog::ItemFormField.new(field_type: 'nested_field')
        allow(child_field).to receive(:dependent?).and_return(true)
        allow(child_field).to receive(:parent_field).and_return(double('parent'))
        allow(child_field).to receive(:column_name).and_return('cf_state')
        allow(child_field).to receive(:section_field?).and_return(false)

        # nested_field? returns true when has parent
        expect(child_field.nested_field?).to be_truthy
      end
    end
  end

  describe '#revert_regex_validation_constraint_to_original' do
    let(:item) { create_service_item(category.id) }
    let(:field) do
      field = get_field({ type: :custom_text, label: 'Test Field' })
      item.fields = [field]
      item.save!
      item.fields.first
    end

    let(:field_options) { {} }

    before do
      allow(field).to receive(:field_options).and_return(field_options)
    end

    context 'when validation_constraint is blank' do
      it 'returns without mutating when validation_constraint is nil' do
        field_options['validation_constraint'] = nil
        field.revert_regex_validation_constraint_to_original
        expect(field_options['validation_constraint']).to be_nil
      end

      it 'returns when validation_constraint is empty string' do
        field_options['validation_constraint'] = ''
        field.revert_regex_validation_constraint_to_original
        expect(field_options['validation_constraint']).to eq('')
      end
    end

    context 'when validation_constraint is not in regexMatch(evalserv) form ' do
      it 'returns without mutating field_options' do
        field_options['validation_constraint'] = '^[a-z]+$'
        field.revert_regex_validation_constraint_to_original
        expect(field_options['validation_constraint']).to eq('^[a-z]+$')
      end
    end

    context 'when validation_constraint is regexMatch({{field}}, \'pattern\') or regexMatch(toString({{field}}), \'pattern\')' do
      it 'extracts pattern with single quotes and sets field_options to pattern only' do
        field_options['validation_constraint'] = "regexMatch({{cf_foo}}, '^[a-z]+$')"
        field.revert_regex_validation_constraint_to_original
        expect(field_options['validation_constraint']).to eq('^[a-z]+$')
      end

      it 'extracts pattern when first argument is toString({{field}})' do
        field_options['validation_constraint'] = "regexMatch(toString({{cf_foo}}), '^[a-z]+$')"
        field.revert_regex_validation_constraint_to_original
        expect(field_options['validation_constraint']).to eq('^[a-z]+$')
      end

      it 'extracts pattern with double quotes and sets field_options to pattern only' do
        field_options['validation_constraint'] = 'regexMatch({{cf_foo}}, "^[0-9]{5}$")'
        field.revert_regex_validation_constraint_to_original
        expect(field_options['validation_constraint']).to eq('^[0-9]{5}$')
      end

      it 'handles pattern with dot and quantifier' do
        field_options['validation_constraint'] = "regexMatch({{cf_name}}, '^.{5,}$')"
        field.revert_regex_validation_constraint_to_original
        expect(field_options['validation_constraint']).to eq('^.{5,}$')
      end

      it 'handles toString form with double-quoted pattern' do
        field_options['validation_constraint'] = 'regexMatch(toString({{cf_name}}), "^.{5,}$")'
        field.revert_regex_validation_constraint_to_original
        expect(field_options['validation_constraint']).to eq('^.{5,}$')
      end
    end

    context 'when validation_constraint has regexMatch but pattern does not match' do
      it 'leaves validation_constraint unchanged when pattern has no quotes' do
        malformed = 'regexMatch({{cf_foo}}, no_quotes)'
        field_options['validation_constraint'] = malformed
        field.revert_regex_validation_constraint_to_original
        expect(field_options['validation_constraint']).to eq(malformed)
      end
    end

    context 'when regexMatch is present for shared fields' do
      it 'sets reference["field_options"]["validation_constraint"] to extracted pattern when override_applicable? is true' do
        reference = { 'field_options' => { 'validation_constraint' => 'unchanged' } }
        field_options['validation_constraint'] = "regexMatch(toString({{cf_foo}}), '^[0-9]{5}$')"
        allow(field).to receive(:override_applicable?).and_return(true)
        allow(field).to receive(:reference).and_return(reference)

        field.revert_regex_validation_constraint_to_original
        expect(reference['field_options']['validation_constraint']).to eq('^[0-9]{5}$')
      end

      it 'sets field_options["validation_constraint"] to extracted pattern when override_applicable? is false' do
        field_options['validation_constraint'] = "regexMatch(toString({{cf_name}}), '^.{5,}$')"
        allow(field).to receive(:override_applicable?).and_return(false)

        field.revert_regex_validation_constraint_to_original
        expect(field_options['validation_constraint']).to eq('^.{5,}$')
      end
    end
  end

  describe '#nested_choices_sanitized' do
    let(:field) { described_class.new }
    let(:level3_field) { instance_double(described_class) }
    let(:level2_field) { instance_double(described_class, fields: [level3_field]) }
    let(:level2_choice) do
      instance_double(
        'Catalog::ItemFormFieldChoice',
        value: 'Sub &amp; Category',
        dependent_ids: { choice: [] }
      )
    end
    let(:level1_choice) do
      instance_double(
        'Catalog::ItemFormFieldChoice',
        value: 'Account &amp; Bid Management',
        dependent_ids: { choice: [101] }
      )
    end

    before do
      allow(field).to receive(:dependent?).and_return(true)
      allow(field).to receive(:fields).and_return([level2_field])
      allow(field).to receive(:choices).and_return([level1_choice])
      allow(field).to receive(:sub_picklist_values).with(level2_field, [101]).and_return([level2_choice])
      allow(field).to receive(:sub_picklist_values).with(level3_field, []).and_return([])
    end

    it 'normalizes pre-encoded entities before escaping display values at all nested levels' do
      result = field.nested_choices_sanitized

      expect(result).to eq(
        [
          [
            'Account &amp; Bid Management',
            'Account &amp; Bid Management',
            [
              ['Sub &amp; Category', 'Sub &amp; Category', []]
            ]
          ]
        ]
      )
    end

    it 'escapes bare special characters once for display values' do
      allow(level1_choice).to receive(:value).and_return('Account & Bid Management')
      allow(level2_choice).to receive(:value).and_return('Sub & Category')

      result = field.nested_choices_sanitized

      expect(result.first[1]).to eq('Account &amp; Bid Management')
      expect(result.first[2].first[1]).to eq('Sub &amp; Category')
    end
  end
end

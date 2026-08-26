# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ApiRequestedItemsHelper, type: :model do
  # Minimal host to exercise the helper methods with ActiveModel::Errors
  class DummyRequestedItemsHelper
    include ApiRequestedItemsHelper
    include ActiveModel::Validations

    attr_reader :errors
    attr_reader :field_param_name

    def initialize
      @errors = ActiveModel::Errors.new(self)
      @field_param_name = {}
    end

    # For validate_custom_fields to work without raising
    def fields_by_key(_fields, _key)
      {}
    end

    # BR store shim
    def store_error_for_br(_key, _value, _field); end
  end

  let(:helper_host) { DummyRequestedItemsHelper.new }

  describe '#validate_custom_fields attachment errors dispatch' do
    it 'routes attachment-like errors to handle_attachment_errors and skips normal branch' do
      # Build faux error objects
      att_error = double('Error',
                         attribute: :attachments,
                         type: :invalid_size,
                         options: { current_size: '45 MB', max_size: '40 MB' })
      non_att_error = double('Error',
                             attribute: :non_attach,
                             type: :invalid,
                             options: {})

      # Fake validator returned by the class under test
      fake_validator = double('RequestItemsFieldValidation',
                              valid?: false,
                              field_param_name: { '123' => {} },
                              desanitized_names: { 'non_attach' => 'non_attach_api' },
                              custom_field_attachments: {},
                              errors: [att_error, non_att_error])

      stubbed_class = class_double('Catalog::RequestItemsFieldValidation').as_stubbed_const
      allow(stubbed_class).to receive(:new).and_return(fake_validator)

      expect(helper_host).to receive(:handle_attachment_errors).with(att_error, false, 0).once

      # Exercise
      helper_host.send(:validate_custom_fields, '123', {}, [], false, [], 0, false, [])

      # Non-attachment error should be added with desanitized field name
      details = helper_host.errors.details[:non_attach_api]
      expect(details.any? { |e| e[:error] == :invalid }).to be(true)
    end
  end

  describe '#handle_attachment_errors' do
    it 'adds error on base key when is_child is false' do
      error = double('Error', attribute: :attachments, type: :invalid_size, options: { current_size: '45 MB', max_size: '40 MB' })
      helper_host.send(:handle_attachment_errors, error, false, 0)
      details = helper_host.errors.details[:attachments]
      expect(details.any? { |e| e[:error] == :invalid_size }).to be(true)
    end

    it 'adds error with child_items_N_ prefix when is_child is true' do
      error = double('Error', attribute: :attachments, type: :invalid_size, options: {})
      helper_host.send(:handle_attachment_errors, error, true, 2)
      # Key becomes "child_items_2_attachments"
      expect(helper_host.errors.details.key?("child_items_2_attachments".to_sym)).to be(true)
      expect(helper_host.errors.details["child_items_2_attachments".to_sym].any? { |e| e[:error] == :invalid_size }).to be(true)
    end
  end

  describe '#merge_custom_field_attachments' do
    it 'returns early when attachments is blank' do
      result = helper_host.send(:merge_custom_field_attachments, nil)
      expect(result).to be_nil
      expect(helper_host.instance_variable_get(:@custom_field_attachments)).to be_nil
    end

    it 'returns early when attachments is empty hash' do
      result = helper_host.send(:merge_custom_field_attachments, {})
      expect(result).to be_nil
    end

    it 'initializes @custom_field_attachments when nil' do
      # Ensure instance variable is nil initially
      helper_host.instance_variable_set(:@custom_field_attachments, nil)

      attachments = { 'cf_attachment_123' => { field_name: 'cf_attachment', value: [1, 2] } }
      helper_host.send(:merge_custom_field_attachments, attachments)

      expect(helper_host.instance_variable_get(:@custom_field_attachments)).to eq(attachments)
    end

    it 'merges attachments into existing @custom_field_attachments' do
      # Set up existing attachments
      existing = { 'cf_attachment_123' => { field_name: 'cf_attachment', value: [1] } }
      helper_host.instance_variable_set(:@custom_field_attachments, existing)

      new_attachments = { 'cf_another_456' => { field_name: 'cf_another', value: [3, 4] } }
      helper_host.send(:merge_custom_field_attachments, new_attachments)

      result = helper_host.instance_variable_get(:@custom_field_attachments)
      expect(result).to include('cf_attachment_123', 'cf_another_456')
      expect(result['cf_attachment_123']).to eq({ field_name: 'cf_attachment', value: [1] })
      expect(result['cf_another_456']).to eq({ field_name: 'cf_another', value: [3, 4] })
    end

    it 'overwrites existing keys on merge' do
      existing = { 'cf_attachment_123' => { field_name: 'cf_attachment', value: [1] } }
      helper_host.instance_variable_set(:@custom_field_attachments, existing)

      updated = { 'cf_attachment_123' => { field_name: 'cf_attachment', value: [5, 6, 7] } }
      helper_host.send(:merge_custom_field_attachments, updated)

      result = helper_host.instance_variable_get(:@custom_field_attachments)
      expect(result['cf_attachment_123'][:value]).to eq([5, 6, 7])
    end
  end

  describe '#merge_attributes_from_db' do
    it 'builds baseline from requested_item, merges request attributes, strips inactive section fields' do
      f1 = double('f1', id: 1, name: 'cf_f1_1', nested_fields: nil)
      f2 = double('f2', id: 2, name: 'cf_f2_1', nested_fields: nil)
      f3 = double('f3', id: 3, name: 'cf_f3_1', nested_fields: nil)
      f4 = double('f4', id: 4, name: 'cf_f4_1', nested_fields: nil)
      section_parent = double(
        'section',
        has_section?: true,
        name: 'cf_dropdown_1',
        sec_fields_with_content_fields: [f1, f2, f3, f4]
      )
      allow(section_parent).to receive(:section_for).with('c2').and_return([f3, f4])
      catalog_item = double('Catalog::Item', fs_visible_fields: [section_parent])
      baseline = { 'cf_dropdown_1' => 'c1', 'cf_f1_1' => 'abc', 'cf_f2_1' => 'def' }
      requested_item = double('RequestedItem')
      allow(requested_item).to receive(:custom_fields_hash).with(strip_id: false, raw_lookup: true).and_return(baseline)
      request_attrs = { 'cf_dropdown_1' => 'c2', 'cf_f3_1' => 'rew', 'cf_f4_1' => 'xyz' }

      result = helper_host.send(:merge_attributes_from_db, catalog_item, requested_item, request_attrs)

      expect(baseline).to eq('cf_dropdown_1' => 'c1', 'cf_f1_1' => 'abc', 'cf_f2_1' => 'def')
      expect(result).to eq(
        'cf_dropdown_1' => 'c2',
        'cf_f3_1' => 'rew',
        'cf_f4_1' => 'xyz'
      )
    end

    it 'drops section children when persisted parent is nil and request omits the parent key' do
      f1 = double('f1', id: 1, name: 'cf_f1_1', nested_fields: nil)
      f2 = double('f2', id: 2, name: 'cf_f2_1', nested_fields: nil)
      f3 = double('f3', id: 3, name: 'cf_f3_1', nested_fields: nil)
      f4 = double('f4', id: 4, name: 'cf_f4_1', nested_fields: nil)
      section_parent = double(
        'section',
        has_section?: true,
        name: 'cf_dropdown_1',
        sec_fields_with_content_fields: [f1, f2, f3, f4]
      )
      allow(section_parent).to receive(:section_for)
      catalog_item = double('Catalog::Item', fs_visible_fields: [section_parent])
      baseline = { 'cf_dropdown_1' => nil, 'cf_f2_1' => false, 'cf_f4_1' => false }
      requested_item = double('RequestedItem')
      allow(requested_item).to receive(:custom_fields_hash).with(strip_id: false, raw_lookup: true).and_return(baseline)
      request_attrs = { 'cf_other_1' => 'z' }

      result = helper_host.send(:merge_attributes_from_db, catalog_item, requested_item, request_attrs)

      expect(result).to eq('cf_dropdown_1' => nil, 'cf_other_1' => 'z')
    end

    it 'drops orphan section children when request merges empty custom fields' do
      f1 = double('f1', id: 1, name: 'cf_f1_1', nested_fields: nil)
      f2 = double('f2', id: 2, name: 'cf_f2_1', nested_fields: nil)
      f3 = double('f3', id: 3, name: 'cf_f3_1', nested_fields: nil)
      f4 = double('f4', id: 4, name: 'cf_f4_1', nested_fields: nil)
      section_parent = double(
        'section',
        has_section?: true,
        name: 'cf_dropdown_1',
        sec_fields_with_content_fields: [f1, f2, f3, f4]
      )
      allow(section_parent).to receive(:section_for)
      catalog_item = double('Catalog::Item', fs_visible_fields: [section_parent])
      baseline = { 'cf_dropdown_1' => nil, 'cf_f2_1' => false, 'cf_f4_1' => false }
      requested_item = double('RequestedItem')
      allow(requested_item).to receive(:custom_fields_hash).with(strip_id: false, raw_lookup: true).and_return(baseline)

      result = helper_host.send(:merge_attributes_from_db, catalog_item, requested_item, {})

      expect(result).to eq('cf_dropdown_1' => nil)
    end

    it 'uses empty baseline when requested_item is nil' do
      catalog_item = double('Catalog::Item', fs_visible_fields: [])
      request_attrs = { 'cf_x_1' => 'a' }
      result = helper_host.send(:merge_attributes_from_db, catalog_item, nil, request_attrs)
      expect(result).to eq('cf_x_1' => 'a')
    end
  end

  describe '#remove_section_fields_of_unselected_choice!' do
    it 'returns early when merged_attributes is blank' do
      catalog_item = double('Catalog::Item')
      expect(catalog_item).not_to receive(:fs_visible_fields)

      helper_host.send(:remove_section_fields_of_unselected_choice!, catalog_item, nil)
      helper_host.send(:remove_section_fields_of_unselected_choice!, catalog_item, {})
    end

    it 'prunes using merged hash when request added no new keys' do
      f1 = double('f1', id: 1, name: 'cf_f1_1', nested_fields: nil)
      f2 = double('f2', id: 2, name: 'cf_f2_1', nested_fields: nil)
      f3 = double('f3', id: 3, name: 'cf_f3_1', nested_fields: nil)
      f4 = double('f4', id: 4, name: 'cf_f4_1', nested_fields: nil)
      section_parent = double(
        'section',
        has_section?: true,
        name: 'cf_dropdown_1',
        sec_fields_with_content_fields: [f1, f2, f3, f4]
      )
      allow(section_parent).to receive(:section_for)
      catalog_item = double('Catalog::Item', fs_visible_fields: [section_parent])

      merged = {
        'cf_dropdown_1' => nil,
        'cf_f2_1' => false,
        'cf_f4_1' => false
      }
      helper_host.send(:remove_section_fields_of_unselected_choice!, catalog_item, merged)
      expect(merged).to eq('cf_dropdown_1' => nil)
    end

    it 'removes from merged keys for section children not in section_for(effective choice)' do
      f1 = double('f1', id: 1, name: 'cf_f1_1', nested_fields: nil)
      f2 = double('f2', id: 2, name: 'cf_f2_1', nested_fields: nil)
      f3 = double('f3', id: 3, name: 'cf_f3_1', nested_fields: nil)
      f4 = double('f4', id: 4, name: 'cf_f4_1', nested_fields: nil)
      section_parent = double(
        'section',
        has_section?: true,
        name: 'cf_dropdown_1',
        sec_fields_with_content_fields: [f1, f2, f3, f4]
      )
      allow(section_parent).to receive(:section_for).with('c2').and_return([f3, f4])
      catalog_item = double('Catalog::Item', fs_visible_fields: [section_parent])
      db_attributes = {
        'cf_dropdown_1' => 'c1',
        'cf_f1_1' => 'abc',
        'cf_f2_1' => 'def'
      }
      request_attributes = {
        'cf_dropdown_1' => 'c2',
        'cf_f3_1' => 'rew',
        'cf_f4_1' => 'xyz'
      }
      merged = db_attributes.merge(request_attributes)

      helper_host.send(:remove_section_fields_of_unselected_choice!, catalog_item, merged)

      expect(merged).to eq(
        'cf_dropdown_1' => 'c2',
        'cf_f3_1' => 'rew',
        'cf_f4_1' => 'xyz'
      )
      expect(section_parent).to have_received(:section_for).with('c2')
    end

    it 'removes all section children from merged when the parent choice is null (no visible branch)' do
      f1 = double('f1', id: 1, name: 'cf_f1_1', nested_fields: nil)
      f2 = double('f2', id: 2, name: 'cf_f2_1', nested_fields: nil)
      f3 = double('f3', id: 3, name: 'cf_f3_1', nested_fields: nil)
      f4 = double('f4', id: 4, name: 'cf_f4_1', nested_fields: nil)
      section_parent = double(
        'section',
        has_section?: true,
        name: 'cf_dropdown_1',
        sec_fields_with_content_fields: [f1, f2, f3, f4]
      )
      allow(section_parent).to receive(:section_for)
      catalog_item = double('Catalog::Item', fs_visible_fields: [section_parent])
      db_attributes = {
        'cf_dropdown_1' => 'c1',
        'cf_f1_1' => 'a',
        'cf_f2_1' => 'b',
        'cf_f3_1' => 'c',
        'cf_f4_1' => 'd'
      }
      request_attributes = { 'cf_dropdown_1' => nil }
      merged = db_attributes.merge(request_attributes)

      helper_host.send(:remove_section_fields_of_unselected_choice!, catalog_item, merged)

      expect(merged).to eq('cf_dropdown_1' => nil)
      expect(section_parent).not_to have_received(:section_for)
    end

    it 'when the section parent key is absent from the request, prunes using the persisted parent value in merged' do
      f1 = double('f1', id: 1, name: 'cf_f1_1', nested_fields: nil)
      section_parent = double(
        'section',
        has_section?: true,
        name: 'cf_dropdown_1',
        sec_fields_with_content_fields: [f1]
      )
      allow(section_parent).to receive(:section_for).with('c1').and_return([f1])
      catalog_item = double('Catalog::Item', fs_visible_fields: [section_parent])
      db_attributes = { 'cf_dropdown_1' => 'c1', 'cf_f1_1' => 'keep' }
      request_attributes = { 'cf_other_1' => 'x' }
      merged = db_attributes.merge(request_attributes)

      helper_host.send(:remove_section_fields_of_unselected_choice!, catalog_item, merged)

      expect(merged).to eq('cf_dropdown_1' => 'c1', 'cf_f1_1' => 'keep', 'cf_other_1' => 'x')
    end

    it 'when merged has nil choice for parent, removes all section children' do
      f1 = double('f1', id: 1, name: 'cf_f1_1', nested_fields: nil)
      f2 = double('f2', id: 2, name: 'cf_f2_1', nested_fields: nil)
      f3 = double('f3', id: 3, name: 'cf_f3_1', nested_fields: nil)
      f4 = double('f4', id: 4, name: 'cf_f4_1', nested_fields: nil)
      section_parent = double(
        'section',
        has_section?: true,
        name: 'cf_dropdown_1',
        sec_fields_with_content_fields: [f1, f2, f3, f4]
      )
      allow(section_parent).to receive(:section_for)
      catalog_item = double('Catalog::Item', fs_visible_fields: [section_parent])
      db_attributes = {
        'cf_dropdown_1' => nil,
        'cf_f2_1' => false,
        'cf_f4_1' => false
      }
      request_attributes = { 'cf_other_1' => 'x' }
      merged = db_attributes.merge(request_attributes)

      helper_host.send(:remove_section_fields_of_unselected_choice!, catalog_item, merged)

      expect(merged).to eq('cf_dropdown_1' => nil, 'cf_other_1' => 'x')
      expect(section_parent).not_to have_received(:section_for)
    end
  end

  describe '#child_field_ids_for_section_choice' do
    it 'returns [] when parent_choice is nil without calling section_for' do
      section_parent = double('section')
      expect(section_parent).not_to receive(:section_for)

      result = helper_host.send(:child_field_ids_for_section_choice, section_parent, nil)

      expect(result).to eq([])
    end

    it 'returns mapped ids from section_for(parent_choice) when a branch is selected' do
      f_a = double('f_a', id: 10)
      f_b = double('f_b', id: 20)
      section_parent = double('section')
      allow(section_parent).to receive(:section_for).with('branch_b').and_return([f_a, f_b])

      result = helper_host.send(:child_field_ids_for_section_choice, section_parent, 'branch_b')

      expect(result).to eq([10, 20])
      expect(section_parent).to have_received(:section_for).with('branch_b')
    end

    it 'returns [] when section_for returns nil for an unknown or invalid choice (no map on nil)' do
      section_parent = double('section')
      allow(section_parent).to receive(:section_for).with('bad_choice').and_return(nil)

      result = helper_host.send(:child_field_ids_for_section_choice, section_parent, 'bad_choice')

      expect(result).to eq([])
    end
  end

  describe '#remove_unselected_section_children!' do
    it 'removes fields not in the selected branch and keeps fields that belong to the branch (inner next + remove)' do
      in_branch = double('in_branch', id: 100, name: 'cf_keep', nested_fields: nil)
      out_branch = double('out_branch', id: 200, name: 'cf_drop', nested_fields: nil)
      section_parent = double(
        'section',
        name: 'cf_dropdown_1',
        sec_fields_with_content_fields: [out_branch, in_branch]
      )
      db_attributes = { 'cf_dropdown_1' => 'x', 'cf_keep' => '1', 'cf_drop' => '2' }
      request_attributes = { 'cf_dropdown_1' => 'choice' }
      merged = db_attributes.merge(request_attributes)
      allow(section_parent).to receive(:section_for).with('choice').and_return([in_branch])

      helper_host.send(:remove_unselected_section_children!, section_parent, merged)

      expect(merged).to eq('cf_dropdown_1' => 'choice', 'cf_keep' => '1')
    end

    it 'removes nested field keys when pruning a branch field that exposes nested_fields (matches remove_field_and_nested_from_attributes!)' do
      nested = double('nested', id: 201, name: 'cf_nested')
      out_branch = double('out_branch', id: 200, name: 'cf_drop', nested_fields: [nested])
      in_branch = double('in_branch', id: 100, name: 'cf_keep', nested_fields: nil)
      section_parent = double(
        'section',
        name: 'cf_dropdown_1',
        sec_fields_with_content_fields: [out_branch, in_branch]
      )
      merged = {
        'cf_dropdown_1' => 'choice',
        'cf_keep' => '1',
        'cf_drop' => '2',
        'cf_nested' => 'n'
      }
      allow(section_parent).to receive(:section_for).with('choice').and_return([in_branch])

      helper_host.send(:remove_unselected_section_children!, section_parent, merged)

      expect(merged).to eq('cf_dropdown_1' => 'choice', 'cf_keep' => '1')
    end

    it 'does nothing when the section parent key is missing from merged and sec_fields is empty' do
      section_parent = double('section', name: 'cf_dropdown_1', sec_fields_with_content_fields: [])
      expect(helper_host).not_to receive(:remove_field_and_nested_from_attributes!)

      helper_host.send(
        :remove_unselected_section_children!,
        section_parent,
        { 'cf_f1' => 'a', 'other' => 'x' }
      )
    end
  end

  describe '#remove_field_and_nested_from_attributes!' do
    it 'deletes only the field name when nested_fields returns nil' do
      attrs = { 'cf_leaf' => 'v', 'keep' => 'x' }
      field = double('field', name: 'cf_leaf', nested_fields: nil)

      helper_host.send(:remove_field_and_nested_from_attributes!, attrs, field)

      expect(attrs).to eq('keep' => 'x')
    end

    it 'deletes the field name and each nested field name when nested_fields is present' do
      nested1 = double('nested1', name: 'cf_nested1')
      nested2 = double('nested2', name: 'cf_nested2')
      field = double('field', name: 'cf_parent', nested_fields: [nested1, nested2])
      attrs = { 'cf_parent' => '1', 'cf_nested1' => '2', 'cf_nested2' => '3', 'other' => 'z' }

      helper_host.send(:remove_field_and_nested_from_attributes!, attrs, field)

      expect(attrs).to eq('other' => 'z')
    end

    it 'deletes only the field name when nested_fields is empty' do
      attrs = { 'cf_solo' => '1', 'keep' => 'y' }
      field = double('field', name: 'cf_solo', nested_fields: [])

      helper_host.send(:remove_field_and_nested_from_attributes!, attrs, field)

      expect(attrs).to eq('keep' => 'y')
    end

    it 'does not recurse into nested fields of nested fields (only single level deep)' do
      grandchild = double('grandchild', name: 'cf_grandchild')
      child = double('child', name: 'cf_child', nested_fields: [grandchild])
      parent = double('parent', name: 'cf_parent', nested_fields: [child])
      attrs = { 'cf_parent' => '1', 'cf_child' => '2', 'cf_grandchild' => '3', 'other' => 'z' }

      helper_host.send(:remove_field_and_nested_from_attributes!, attrs, parent)

      expect(attrs).to eq('cf_grandchild' => '3', 'other' => 'z')
    end
  end

  describe '#process_custom_validation' do
    it 'delegates to ValidationEvaluator with CatalogItemAdapter and custom_fields' do
      item = double('Catalog::Item')
      custom_fields = { 'cf_quantity_1' => 5 }
      expected_result = []

      allow(FormService::Expression::Evaluators::ValidationEvaluator).to receive(:call)
        .with(adapter: kind_of(FormService::Formula::Adapters::CatalogItemAdapter), attributes: custom_fields)
        .and_return(expected_result)

      result = helper_host.send(:process_custom_validation, item, custom_fields)

      expect(result).to eq(expected_result)
      expect(FormService::Expression::Evaluators::ValidationEvaluator).to have_received(:call)
        .with(adapter: kind_of(FormService::Formula::Adapters::CatalogItemAdapter), attributes: custom_fields)
    end

    it 'returns array of failing field objects when ValidationEvaluator returns errors' do
      item = double('Catalog::Item')
      custom_fields = {}
      failing_field = double('field', api_name: 'cf_quantity', field_options: { 'validation_error_message' => 'Must be > 0' })

      allow(FormService::Expression::Evaluators::ValidationEvaluator).to receive(:call).and_return([failing_field])

      result = helper_host.send(:process_custom_validation, item, custom_fields)

      expect(result).to eq([failing_field])
    end
  end

  describe '#build_attributes_for_field_validation' do
    it 'returns empty hash when custom_fields_hash is blank' do
      item = double('Item', display_id: 1)
      helper_host.instance_variable_set(:@field_param_name, 1 => { 'custom_text' => 'cf_custom_text_1' })
      expect(helper_host.send(:build_attributes_for_field_validation, item, nil)).to eq({})
      expect(helper_host.send(:build_attributes_for_field_validation, item, {})).to eq({})
    end

    it 'returns empty hash when field_param_name has no mapping for item.display_id' do
      item = double('Item', display_id: 30)
      helper_host.instance_variable_set(:@field_param_name, {})
      expect(helper_host.send(:build_attributes_for_field_validation, item, { 'custom_text' => 't' })).to eq({})
    end

    it 'maps custom_fields_hash keys to internal field names using field_param_name' do
      item = double('Item', display_id: 30)
      helper_host.instance_variable_set(:@field_param_name, 30 => { 'custom_text' => 'cf_custom_text_1' })
      result = helper_host.send(:build_attributes_for_field_validation, item, { 'custom_text' => 't' })
      expect(result).to eq('cf_custom_text_1' => 't')
    end

    it 'skips keys not in field_param_name mapping' do
      item = double('Item', display_id: 30)
      helper_host.instance_variable_set(:@field_param_name, 30 => { 'custom_text' => 'cf_custom_text_1' })
      result = helper_host.send(:build_attributes_for_field_validation, item, { 'custom_text' => 't', 'unknown' => 'x' })
      expect(result).to eq('cf_custom_text_1' => 't')
    end

    it 'returns empty hash when item.display_id is nil' do
      item = double('Item', display_id: nil)
      helper_host.instance_variable_set(:@field_param_name, 30 => { 'custom_text' => 'cf_custom_text_1' })
      expect(helper_host.send(:build_attributes_for_field_validation, item, { 'custom_text' => 't' })).to eq({})
    end

    it 'handles multiple fields for same item' do
      item = double('Item', display_id: 29)
      helper_host.instance_variable_set(:@field_param_name, 29 => { 'custom_text' => 'cf_custom_text_1', 'custom_text_2' => 'cf_custom_text_2_1' })
      result = helper_host.send(:build_attributes_for_field_validation, item, { 'custom_text' => 'a', 'custom_text_2' => 'b' })
      expect(result).to eq('cf_custom_text_1' => 'a', 'cf_custom_text_2_1' => 'b')
    end
  end

  describe '#add_custom_validation_errors' do
    it 'adds an error per failing field with :custom_validation type, message and meta (parent item)' do
      allow(Current).to receive(:private_api?).and_return(true)
      item = double('Item', display_id: 1)
      field1 = double('field', api_name: 'cf_quantity', field_options: { 'validation_error_message' => 'Quantity must be greater than 0' })
      field2 = double('field', api_name: 'cf_price', field_options: { 'validation_error_message' => 'Price must be positive' })
      error_fields = [field1, field2]

      helper_host.send(:add_custom_validation_errors, error_fields, item, is_child_item: false)

      expect(helper_host.errors[:cf_quantity].present?).to be true
      expect(helper_host.errors[:cf_price].present?).to be true
      details_quantity = helper_host.errors.details[:cf_quantity] || helper_host.errors.details['cf_quantity']
      expect(details_quantity).not_to be_empty
      expect(details_quantity.first[:error] || details_quantity.first['error']).to eq(:custom_validation)
      expect(details_quantity.first[:meta] || details_quantity.first['meta']).to eq({ type: :inline })
      expect(helper_host.errors.messages[:cf_quantity].first).to include('Quantity must be greater than 0')
      details_price = helper_host.errors.details[:cf_price] || helper_host.errors.details['cf_price']
      expect(details_price.first[:meta] || details_price.first['meta']).to eq({ type: :inline })
      expect(helper_host.errors.messages[:cf_price].first).to include('Price must be positive')
    end

    it 'includes item_id and field_name in meta when is_child_item is true, and uses child_items_<index>_<api_name> key' do
      allow(Current).to receive(:private_api?).and_return(true)
      item = double('Item', display_id: 99)
      field = double('field', api_name: 'cf_quantity', field_options: { 'validation_error_message' => 'Invalid' })
      error_fields = [field]

      helper_host.send(:add_custom_validation_errors, error_fields, item, is_child_item: true, child_index: 2)

      key = :"child_items_2_cf_quantity"
      expect(helper_host.errors[key].present?).to be true
      details = helper_host.errors.details[key] || helper_host.errors.details['child_items_2_cf_quantity']
      expect(details.any? { |d| (d[:meta] || d['meta']) == { type: :inline, item_id: 99, field_name: 'cf_quantity' } }).to be true
    end

    it 'does not add meta when public API and not support_portal' do
      allow(Current).to receive(:private_api?).and_return(false)
      item = double('Item', display_id: 1)
      field = double('field', api_name: 'cf_quantity', field_options: { 'validation_error_message' => 'Invalid' })

      helper_host.send(:add_custom_validation_errors, [field], item, is_child_item: false)

      details = helper_host.errors.details[:cf_quantity] || helper_host.errors.details['cf_quantity']
      expect(details.first[:meta]).to be_nil
    end

    it 'adds meta when support_portal is true even when not private API' do
      allow(Current).to receive(:private_api?).and_return(false)
      item = double('Item', display_id: 1)
      field = double('field', api_name: 'cf_quantity', field_options: { 'validation_error_message' => 'Invalid' })

      helper_host.send(:add_custom_validation_errors, [field], item, is_child_item: false, support_portal: true)

      details = helper_host.errors.details[:cf_quantity] || helper_host.errors.details['cf_quantity']
      expect(details.first[:meta] || details.first['meta']).to eq({ type: :inline })
    end

    it 'does not add errors when error_fields is empty' do
      item = double('Item', display_id: 1)
      expect { helper_host.send(:add_custom_validation_errors, [], item) }.not_to change { helper_host.errors.size }
    end
  end
end

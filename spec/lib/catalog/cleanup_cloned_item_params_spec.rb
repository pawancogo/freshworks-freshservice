# frozen_string_literal: true
require 'spec_helper'
RSpec.describe Catalog::CleanupClonedItemParams, type: :integration do
  context '#perform' do
    it 'should cleanup shared dropdown field' do
      dropdown_field = { 'parent_id' => nil, 'id' => '8ce2740f-a994-409d-9fb8-94690ffc0910', 'account_id' => Account.current.id, 'form_id' => 1455, 'name' => 'cf_test_dropdown_7493516', 'column_name' => nil, 'label' => 'Test Dropdown', 'type' => 1003, 'field_options' => {'visible_in_agent_portal' => 'true', 'pdf' => 'true', 'im_api_name' => 'it::service_catalog_reference_form::cf_test_dropdown', 'reference_attributes' => '{\'label\':\'Test Dropdown\',\'placeholder\':\'\',\'required\':true,\'deleted\':false}', 'required_for_create' => 'false', 'visible_in_portal' => 'true', 'visible_in_public' => 'false', 'requester_can_edit' => 'true', 'required_for_closure' => 'false', 'displayed_to_approver' => 'true', 'displayed_to_requester' => 'true', 'derived_option_preferences' => '[\'im_api_name\',\'derived_option_preferences\',\'derived_attribute_preferences\',\'visible_in_public\']', 'derived_attribute_preferences' => '[]'}, 'derived' => true, 'reference' => {'form_id' => '5b71f948-7225-43b6-8b59-037875c9ba6b', 'field_id' => '2f728d49-bb4d-4c5d-ba3f-3e97822aec70', 'field_options' => {'visible_in_agent_portal' => 'true', 'pdf' => 'true', 'im_api_name' => 'it::service_catalog_reference_form::cf_test_dropdown', 'reference_attributes' => '{\'label\':\'Test Dropdown\',\'placeholder\':\'\',\'required\':true,\'deleted\':false}', 'required_for_create' => 'false', 'visible_in_portal' => 'true', 'visible_in_public' => 'false', 'requester_can_edit' => 'true', 'required_for_closure' => 'false', 'displayed_to_approver' => 'true', 'displayed_to_requester' => 'true'}, 'validations' => {}}, 'choices' => [{'id' => 'ec35dd9a-ce5f-4b3a-bdd8-a90cb45d538d', 'type' => nil, 'internal_name' => 'it::service_catalog_reference_form::cf_test_dropdown::test_choice_1', 'value' => 'Test Choice 1', 'position' => 1, 'editable' => false, 'custom' => false, 'dependent_ids' => {}, 'choice_options' => {}, 'field_id' => '8ce2740f-a994-409d-9fb8-94690ffc0910'}], 'fields' => [] }
      described_class.new(field: dropdown_field, parent_field: nil, nested_level_field: false).perform
      expect(dropdown_field['id']).to eq(nil)
      expect(dropdown_field['field_options']['im_api_name']).to eq(nil)
      expect(dropdown_field['parent_id']).to eq(nil)
      expect(dropdown_field['action']).to eq('create')
      dropdown_field['choices'].each do |ch|
        expect(ch['field_id']).to eq(nil)
        expect(ch['internal_name']).to eq(nil)
        expect(ch['id']).not_to be_nil
      end
    end

    it 'should cleanup shared multi dropdown field' do
      multi_dropdown_field = { 'parent_id' => nil, 'id' => '8fdb44f5-1489-4faa-b701-2bf8aea2da6f', 'account_id' => Account.current.id, 'form_id' => 1465, 'name' => 'test_multi_dropdown_7493516', 'column_name' => nil, 'label' => 'Test Multi Dropdown', 'type' => 1019, 'field_options' => {'visible_in_agent_portal' => 'true', 'pdf' => 'true', 'im_api_name' => 'it::service_catalog_reference_form::test_multi_dropdown', 'reference_attributes' => '{\'label\':\'Test Multi Dropdown\',\'placeholder\':\'\',\'required\':false,\'deleted\':false}', 'required_for_create' => 'false', 'visible_in_portal' => 'true', 'visible_in_public' => 'false', 'requester_can_edit' => 'true', 'required_for_closure' => 'false', 'displayed_to_approver' => 'true', 'displayed_to_requester' => 'true', 'derived_option_preferences' => '[\'im_api_name\',\'derived_option_preferences\',\'derived_attribute_preferences\',\'visible_in_public\']', 'derived_attribute_preferences' => '[\'placeholder\']'}, 'derived' => true, 'reference' => {'form_id' => '5b71f948-7225-43b6-8b59-037875c9ba6b', 'field_id' => '87314b4d-62b2-430a-b9a2-72942fc8767a', 'field_options' => {'visible_in_agent_portal' => 'true', 'pdf' => 'true', 'im_api_name' => 'it::service_catalog_reference_form::test_multi_dropdown', 'reference_attributes' => '{\'label\':\'Test Multi Dropdown\',\'placeholder\':\'\',\'required\':false,\'deleted\':false}', 'required_for_create' => 'false', 'visible_in_portal' => 'true', 'visible_in_public' => 'false', 'requester_can_edit' => 'true', 'required_for_closure' => 'false', 'displayed_to_approver' => 'true', 'displayed_to_requester' => 'true'}, 'validations' => {}}, 'choices' => [{'id' => '433013dd-0629-4821-9773-1e1d792d0a5e', 'type' => nil, 'internal_name' => 'it::service_catalog_reference_form::test_multi_dropdown::test_choice_1', 'value' => 'Test Choice 1', 'position' => 1, 'editable' => false, 'custom' => false, 'dependent_ids' => {}, 'choice_options' => {}, 'field_id' => '8fdb44f5-1489-4faa-b701-2bf8aea2da6f'}, {'id' => '1396d284-1bc0-49c6-a36a-42f757bac549', 'type' => nil, 'internal_name' => 'it::service_catalog_reference_form::test_multi_dropdown::test_choice_2', 'value' => 'Test Choice 2', 'position' => 2, 'editable' => false, 'custom' => false, 'dependent_ids' => {}, 'choice_options' => {}, 'field_id' => '8fdb44f5-1489-4faa-b701-2bf8aea2da6f'}], 'fields' => [] }
      described_class.new(field: multi_dropdown_field, parent_field: nil, nested_level_field: false).perform
      expect(multi_dropdown_field['id']).to eq(nil)
      expect(multi_dropdown_field['field_options']['im_api_name']).to eq(nil)
      expect(multi_dropdown_field['parent_id']).to eq(nil)
      expect(multi_dropdown_field['action']).to eq('create')
      multi_dropdown_field['choices'].each do |ch|
        expect(ch['field_id']).to eq(nil)
        expect(ch['internal_name']).to eq(nil)
        expect(ch['id']).not_to be_nil
      end
    end

    it 'should cleanup nested first level field' do
      nested_field = { 'parent_id' => nil, 'id' => '2fe7b6f0-83e5-4ba4-81c9-511b8cbf153d', 'account_id' => Account.current.id, 'form_id' => 1458, 'name' => 'cf_stage_one_7493516', 'column_name' => nil, 'label' => 'Stage One', 'type' => 1003, 'field_options' => {'visible_in_agent_portal' => 'true', 'pdf' => 'true', 'im_api_name' => 'it::service_catalog_reference_form::cf_stage_one', 'reference_attributes' => '{\'label\':\'Stage One\',\'placeholder\':\'\',\'required\':false,\'deleted\':false}', 'required_for_create' => 'false', 'visible_in_portal' => 'true', 'visible_in_public' => 'false', 'requester_can_edit' => 'true', 'required_for_closure' => 'false', 'displayed_to_approver' => 'true', 'displayed_to_requester' => 'true', 'dependent' => 'true', 'derived_option_preferences' => '[\'im_api_name\',\'derived_option_preferences\',\'derived_attribute_preferences\',\'visible_in_public\']', 'derived_attribute_preferences' => '[]'}, 'derived' => true, 'reference' => {'form_id' => '5b71f948-7225-43b6-8b59-037875c9ba6b', 'field_id' => 'a288a396-5789-471a-b5a8-0e499d99147f', 'field_options' => {'visible_in_agent_portal' => 'true', 'pdf' => 'true', 'im_api_name' => 'it::service_catalog_reference_form::cf_stage_one', 'reference_attributes' => '{\'label\':\'Stage One\',\'placeholder\':\'\',\'required\':false,\'deleted\':false}', 'required_for_create' => 'false', 'visible_in_portal' => 'true', 'visible_in_public' => 'false', 'requester_can_edit' => 'true', 'required_for_closure' => 'false', 'displayed_to_approver' => 'true', 'displayed_to_requester' => 'true', 'dependent' => 'true'}, 'validations' => {}}, 'choices' => [{'id' => '4cae85be-6510-4839-8ee6-902a5571c932', 'type' => nil, 'internal_name' => 'it::service_catalog_reference_form::cf_stage_one::category_1', 'value' => 'category 1', 'position' => 1, 'editable' => false, 'custom' => false, 'dependent_ids' => {'choice' => %w(be21b615-37da-4568-8aa9-44fa9f4027b8 e2169171-4907-4c91-bc98-78fb360183d4 ffbb4491-343c-4826-a21e-c114dce1c61f)}, 'choice_options' => {}, 'field_id' => '2fe7b6f0-83e5-4ba4-81c9-511b8cbf153d', 'label' => 'category 1', 'display_id' => '4cae85be-6510-4839-8ee6-902a5571c932', 'level' => 1}, {'id' => 'e75fd657-e2a4-4a73-8ca2-29bc13939925', 'type' => nil, 'internal_name' => 'it::service_catalog_reference_form::cf_stage_one::category_2', 'value' => 'category 2', 'position' => 2, 'editable' => false, 'custom' => false, 'dependent_ids' => {'choice' => %w(087fce59-1f84-40dc-a4fd-3b872e249783)}, 'choice_options' => {}, 'field_id' => '2fe7b6f0-83e5-4ba4-81c9-511b8cbf153d', 'label' => 'category 2', 'display_id' => 'e75fd657-e2a4-4a73-8ca2-29bc13939925', 'level' => 1}], 'fields' => [] }
      described_class.new(field: nested_field, parent_field: nil, nested_level_field: false).perform
      expect(nested_field['id']).to eq(nil)
      expect(nested_field['field_options']['im_api_name']).to eq(nil)
      expect(nested_field['parent_id']).to eq(nil)
      expect(nested_field['action']).to eq('create')
      nested_field['choices'].each do |ch|
        expect(ch['field_id']).to eq(nil)
        expect(ch['internal_name']).to eq(nil)
        expect(ch['id']).not_to be_nil
      end
    end

    it 'should cleanup nested 2/3 level field' do
      nested_level_field = { 'parent_id' => '448b06c2-7c90-4619-9206-2b2c900bf328', 'id' => 'b5b8327e-fd55-46bf-9703-a3dc70ac3de1', 'account_id' => Account.current.id, 'form_id' => 1458, 'name' => 'cf_01_stage_three_7493516', 'column_name' => nil, 'label' => 'Stage Three', 'type' => 1003, 'field_options' => {'reference_attributes' => '{\'label\':\'Stage Three\',\'placeholder\':\'\',\'required\':false,\'deleted\':false}', 'required_for_create' => 'false', 'visible_in_portal' => 'true', 'visible_in_public' => 'false', 'displayed_to_approver' => 'true', 'visible_in_agent_portal' => 'true', 'pdf' => 'true', 'im_api_name' => 'it::service_catalog_reference_form::cf_stage_three', 'requester_can_edit' => 'true', 'required_for_closure' => 'false', 'displayed_to_requester' => 'true', 'dependent' => 'true', 'derived_option_preferences' => '[\'im_api_name\',\'derived_option_preferences\',\'derived_attribute_preferences\',\'visible_in_public\']', 'derived_attribute_preferences' => '[]'}, 'derived' => true, 'reference' => {'form_id' => '5b71f948-7225-43b6-8b59-037875c9ba6b', 'field_id' => 'b5b8327e-fd55-46bf-9703-a3dc70ac3de1', 'field_options' => {'reference_attributes' => '{\'label\':\'Stage Three\',\'placeholder\':\'\',\'required\':false,\'deleted\':false}', 'required_for_create' => 'false', 'visible_in_portal' => 'true', 'visible_in_public' => 'false', 'displayed_to_approver' => 'true', 'visible_in_agent_portal' => 'true', 'pdf' => 'true', 'im_api_name' => 'it::service_catalog_reference_form::cf_stage_three', 'requester_can_edit' => 'true', 'required_for_closure' => 'false', 'displayed_to_requester' => 'true', 'dependent' => 'true'}, 'validations' => {}}, 'choices' => [{'id' => 'a95b4c47-4484-4345-bde7-2d0a281053f0', 'type' => nil, 'internal_name' => 'it::service_catalog_reference_form::cf_stage_one::category_1::subcategory_1::item_1', 'value' => 'item 1', 'position' => 2, 'editable' => false, 'custom' => false, 'dependent_ids' => {'choice' => []}, 'choice_options' => {}, 'field_id' => 'b5b8327e-fd55-46bf-9703-a3dc70ac3de1', 'display_id' => 'a95b4c47-4484-4345-bde7-2d0a281053f0', 'label' => 'item 1', 'level' => 3}, {'id' => 'a69351ef-092d-47cb-9cc7-7156e517ada6', 'type' => nil, 'internal_name' => 'it::service_catalog_reference_form::cf_stage_one::category_1::subcategory_1::item_2', 'value' => 'item 2', 'position' => 2, 'editable' => false, 'custom' => false, 'dependent_ids' => {'choice' => []}, 'choice_options' => {}, 'field_id' => 'b5b8327e-fd55-46bf-9703-a3dc70ac3de1', 'display_id' => 'a69351ef-092d-47cb-9cc7-7156e517ada6', 'label' => 'item 2', 'level' => 3}, {'id' => '43ad4524-36d8-4b44-8255-dd8365e6b613', 'type' => nil, 'internal_name' => 'it::service_catalog_reference_form::cf_stage_one::category_1::subcategory_2::item_1', 'value' => 'item 1', 'position' => 2, 'editable' => false, 'custom' => false, 'dependent_ids' => {'choice' => []}, 'choice_options' => {}, 'field_id' => 'b5b8327e-fd55-46bf-9703-a3dc70ac3de1', 'display_id' => '43ad4524-36d8-4b44-8255-dd8365e6b613', 'label' => 'item 1', 'level' => 3}, {'id' => 'bb290228-762c-4005-8bf3-894662548a2f', 'type' => nil, 'internal_name' => 'it::service_catalog_reference_form::cf_stage_one::category_1::subcategory_2::item_2', 'value' => 'item 2', 'position' => 2, 'editable' => false, 'custom' => false, 'dependent_ids' => {'choice' => []}, 'choice_options' => {}, 'field_id' => 'b5b8327e-fd55-46bf-9703-a3dc70ac3de1', 'display_id' => 'bb290228-762c-4005-8bf3-894662548a2f', 'label' => 'item 2', 'level' => 3}, {'id' => 'a31f342e-40d8-47ca-8a7f-2d2c30ea9162', 'type' => nil, 'internal_name' => 'it::service_catalog_reference_form::cf_stage_one::category_2::subcategory_1::item_1', 'value' => 'item 1', 'position' => 3, 'editable' => false, 'custom' => false, 'dependent_ids' => {'choice' => []}, 'choice_options' => {}, 'field_id' => 'b5b8327e-fd55-46bf-9703-a3dc70ac3de1', 'display_id' => 'a31f342e-40d8-47ca-8a7f-2d2c30ea9162', 'label' => 'item 1', 'level' => 3}, {'id' => 'fe00864b-17a0-4f7a-b7a0-4067e2786ea5', 'type' => nil, 'internal_name' => 'it::service_catalog_reference_form::cf_stage_one::category_2::subcategory_1::item_2', 'value' => 'item 2', 'position' => 3, 'editable' => false, 'custom' => false, 'dependent_ids' => {'choice' => []}, 'choice_options' => {}, 'field_id' => 'b5b8327e-fd55-46bf-9703-a3dc70ac3de1', 'display_id' => 'fe00864b-17a0-4f7a-b7a0-4067e2786ea5', 'label' => 'item 2', 'level' => 3}], 'fields' => [] }
      described_class.new(field: nested_level_field, parent_field: nil, nested_level_field: true).perform
      expect(nested_level_field['id']).not_to be_nil
      expect(nested_level_field['field_options']['im_api_name']).to eq(nil)
      expect(nested_level_field['parent_id']).to eq(nil)
      expect(nested_level_field['action']).to eq('create')
      nested_level_field['choices'].each do |ch|
        expect(ch['field_id']).to eq(nil)
        expect(ch['internal_name']).to eq(nil)
        expect(ch['id']).not_to be_nil
      end
    end

    it 'should sanitize derived lookup field' do
      lookup_field = { 'parent_id' => nil, 'id' => '95870c09-847b-4592-89ef-90aa7774cda4', 'account_id' => Account.current.id, 'form_id' => 1462, 'name' => 'cf_test_lookup_7493516', 'column_name' => nil, 'label' => 'Test Lookup', 'type' => 501, 'field_options' => {'reference_attributes' => '{\'label\':\'Test Lookup\',\'placeholder\':\'\',\'required\':false,\'deleted\':false}', 'required_for_create' => 'false', 'visible_in_portal' => 'true', 'link' => '/lookup_choices', 'visible_in_public' => 'false', 'displayed_to_approver' => 'true', 'data_source' => '5', 'visible_in_agent_portal' => 'true', 'pdf' => 'true', 'im_api_name' => 'it::service_catalog_reference_form::cf_test_lookup', 'requester_can_edit' => 'true', 'required_for_closure' => 'false', 'conditions' => {'agent' => [{'name' => 'department_id', 'operator' => 'is', 'value' => 19, 'display_name' => 'HRA'}], 'requester' => [{'name' => 'location_id', 'operator' => 'is', 'value' => 27}]}, 'displayed_to_requester' => 'true', 'same_as_agent' => 'false', 'derived_option_preferences' => '[\'im_api_name\',\'derived_option_preferences\',\'derived_attribute_preferences\',\'visible_in_public\']', 'derived_attribute_preferences' => '[]'}, 'derived' => true, 'reference' => {'form_id' => '5b71f948-7225-43b6-8b59-037875c9ba6b', 'field_id' => 'ae3874f1-48eb-405e-9302-99716d6fd01f', 'field_options' => {'reference_attributes' => '{\'label\':\'Test Lookup\',\'placeholder\':\'\',\'required\':false,\'deleted\':false}', 'required_for_create' => 'false', 'visible_in_portal' => 'true', 'link' => '/lookup_choices', 'visible_in_public' => 'false', 'displayed_to_approver' => 'true', 'data_source' => '5', 'visible_in_agent_portal' => 'true', 'pdf' => 'true', 'im_api_name' => 'it::service_catalog_reference_form::cf_test_lookup', 'requester_can_edit' => 'true', 'required_for_closure' => 'false', 'conditions' => {'agent' => [{'name' => 'department_id', 'operator' => 'is', 'value' => 19, 'display_name' => 'HRA'}], 'requester' => [{'name' => 'location_id', 'operator' => 'is', 'value' => 27}]}, 'displayed_to_requester' => 'true', 'same_as_agent' => 'false'}, 'validations' => {}}, 'choices' => [], 'fields' => [] }
      described_class.new(field: lookup_field, parent_field: nil, nested_level_field: false).perform
      expect(lookup_field['id']).to eq(nil)
      expect(lookup_field['field_options']['im_api_name']).to eq(nil)
      expect(lookup_field['parent_id']).to eq(nil)
      expect(lookup_field['action']).to eq('create')
      expect(lookup_field['reference']['field_options']['conditions'].is_a?(String)).to be_truthy
    end

    it 'should sanitize derived lookup field without conditions' do
      lookup_field = { 'parent_id' => nil, 'id' => '95870c09-847b-4592-89ef-90aa7774cda4', 'account_id' => Account.current.id, 'form_id' => 1462, 'name' => 'cf_test_lookup_7493516', 'column_name' => nil, 'label' => 'Test Lookup', 'type' => 501, 'field_options' => {'reference_attributes' => '{\'label\':\'Test Lookup\',\'placeholder\':\'\',\'required\':false,\'deleted\':false}', 'required_for_create' => 'false', 'visible_in_portal' => 'true', 'link' => '/lookup_choices', 'visible_in_public' => 'false', 'displayed_to_approver' => 'true', 'data_source' => '5', 'visible_in_agent_portal' => 'true', 'pdf' => 'true', 'im_api_name' => 'it::service_catalog_reference_form::cf_test_lookup', 'requester_can_edit' => 'true', 'required_for_closure' => 'false', 'displayed_to_requester' => 'true', 'same_as_agent' => 'false', 'derived_option_preferences' => '[\'im_api_name\',\'derived_option_preferences\',\'derived_attribute_preferences\',\'visible_in_public\']', 'derived_attribute_preferences' => '[]'}, 'derived' => true, 'reference' => {'form_id' => '5b71f948-7225-43b6-8b59-037875c9ba6b', 'field_id' => 'ae3874f1-48eb-405e-9302-99716d6fd01f', 'field_options' => {'reference_attributes' => '{\'label\':\'Test Lookup\',\'placeholder\':\'\',\'required\':false,\'deleted\':false}', 'required_for_create' => 'false', 'visible_in_portal' => 'true', 'link' => '/lookup_choices', 'visible_in_public' => 'false', 'displayed_to_approver' => 'true', 'data_source' => '5', 'visible_in_agent_portal' => 'true', 'pdf' => 'true', 'im_api_name' => 'it::service_catalog_reference_form::cf_test_lookup', 'requester_can_edit' => 'true', 'required_for_closure' => 'false', 'displayed_to_requester' => 'true', 'same_as_agent' => 'false'}, 'validations' => {}}, 'choices' => [], 'fields' => [] }
      described_class.new(field: lookup_field, parent_field: nil, nested_level_field: false).perform
      expect(lookup_field['id']).to eq(nil)
      expect(lookup_field['field_options']['im_api_name']).to eq(nil)
      expect(lookup_field['parent_id']).to eq(nil)
      expect(lookup_field['action']).to eq('create')
      expect(lookup_field['reference']['field_options']['conditions']).to be_nil
    end
  end

  context '#derived_lookup_field?' do

    it 'should return false if it is not a derived field' do
      result = described_class.new(field: { 'derived' => false, 'type' => 501 }, parent_field: nil, nested_level_field: false).safe_send(:derived_lookup_field?)
      expect(result).to be_falsey
    end

    it 'should return false if type is not present' do
      result = described_class.new(field: { 'derived' => true }, parent_field: nil, nested_level_field: false).safe_send(:derived_lookup_field?)
      expect(result).to be_falsey
    end

    it 'should return false if type is not lookup' do
      result = described_class.new(field: { 'derived' => true, 'type' => 1003 }, parent_field: nil, nested_level_field: false).safe_send(:derived_lookup_field?)
      expect(result).to be_falsey
    end

    it 'should return true if type is single lookup and derived' do
      result = described_class.new(field: { 'derived' => true, 'type' => 501 }, parent_field: nil, nested_level_field: false).safe_send(:derived_lookup_field?)
      expect(result).to be_truthy
    end

    it 'should return true if type is multi lookup and derived' do
      result = described_class.new(field: { 'derived' => true, 'type' => 502 }, parent_field: nil, nested_level_field: false).safe_send(:derived_lookup_field?)
      expect(result).to be_truthy
    end
  end

  context '#lookup handling' do
    let(:parent_field) { { 'field_options' => { 'section_info' => [].to_json }, 'choices' => [] } }

    describe '#non_string_conditions_present?' do
      it 'returns true when conditions is an empty array' do
        field = { 'reference' => { 'field_options' => { 'conditions' => [] } } }
        obj = described_class.new(field: field, parent_field: parent_field, nested_level_field: nil)
        expect(obj.send(:non_string_conditions_present?)).to eq(true)
      end

      it 'returns true when conditions is a Hash' do
        field = { 'reference' => { 'field_options' => { 'conditions' => { a: 1 } } } }
        obj = described_class.new(field: field, parent_field: parent_field, nested_level_field: nil)
        expect(obj.send(:non_string_conditions_present?)).to eq(true)
      end

      it 'returns false when conditions is a JSON String' do
        field = { 'reference' => { 'field_options' => { 'conditions' => { a: 1 }.to_json } } }
        obj = described_class.new(field: field, parent_field: parent_field, nested_level_field: nil)
        expect(obj.send(:non_string_conditions_present?)).to eq(false)
      end

      it 'returns false when conditions is nil' do
        field = { 'reference' => { 'field_options' => { 'conditions' => nil } } }
        obj = described_class.new(field: field, parent_field: parent_field, nested_level_field: nil)
        expect(obj.send(:non_string_conditions_present?)).to eq(false)
      end
    end

    describe '#sanitize_derived_lookup' do
      it 'converts Hash conditions to JSON string' do
        field = { 'reference' => { 'field_options' => { 'conditions' => { key: 'val' } } } }
        obj = described_class.new(field: field, parent_field: parent_field, nested_level_field: nil)
        obj.send(:sanitize_derived_lookup)
        expect(field.dig('reference', 'field_options', 'conditions')).to eq({ key: 'val' }.to_json)
      end

      it 'converts empty array conditions to JSON string []' do
        field = { 'reference' => { 'field_options' => { 'conditions' => [] } } }
        obj = described_class.new(field: field, parent_field: parent_field, nested_level_field: nil)
        obj.send(:sanitize_derived_lookup)
        expect(field.dig('reference', 'field_options', 'conditions')).to eq([].to_json)
      end

      it 'leaves string conditions unchanged' do
        field = { 'reference' => { 'field_options' => { 'conditions' => '[{"k":"v"}]' } } }
        obj = described_class.new(field: field, parent_field: parent_field, nested_level_field: nil)
        obj.send(:sanitize_derived_lookup)
        expect(field.dig('reference', 'field_options', 'conditions')).to eq('[{"k":"v"}]')
      end

      it 'does nothing when conditions is nil' do
        field = { 'reference' => { 'field_options' => { 'conditions' => nil } } }
        obj = described_class.new(field: field, parent_field: parent_field, nested_level_field: nil)
        obj.send(:sanitize_derived_lookup)
        expect(field.dig('reference', 'field_options', 'conditions')).to be_nil
      end
    end
  end
end

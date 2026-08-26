# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Itil::CustomFormFieldBlueprint do
  include ItilFieldsHelper
  include WorkspaceHelper
  include Itil::ChangeHelper
  include Itil::BoLegoHelper

  before_all do
    @account.make_current
  end

  describe 'JSON render' do

    it 'should skip a choice having null display id' do
      c_field = create_custom_field('change', { field_type: 'custom_multi_select_dropdown' })
      allow_any_instance_of(Itil::CustomFormField).to receive(:picklist_values).and_return(mock_picklist_values(c_field.id, :display_id))
      json = Itil::CustomFormFieldBlueprint.render_as_hash(c_field, view: :central_skeleton)
      (json.keys).should include(:choices)
      (json[:choices].size).should eql(4)
      json[:choices].each do |choice|
        (choice[1]).should_not be_nil
      end
    end

    it 'should skip a choice having null value' do
      c_field = create_custom_field('change', { field_type: 'custom_multi_select_dropdown' })
      allow_any_instance_of(Itil::CustomFormField).to receive(:picklist_values).and_return(mock_picklist_values(c_field.id, :value))
      json = Itil::CustomFormFieldBlueprint.render_as_hash(c_field, view: :central_skeleton)
      (json.keys).should include(:choices)
      (json[:choices].size).should eql(4)
      json[:choices].each do |choice|
        (choice[0]).should_not be_nil
      end
    end

    it 'should render central_heavy_fields fields when heavy_fields view is selected' do
      expected_keys = %w(active position required deleted choices required_for_closure)
      c_field = create_custom_field('change', { field_type: 'custom_multi_select_dropdown' })
      allow_any_instance_of(Itil::CustomFormField).to receive(:picklist_values).and_return(
        mock_picklist_values(c_field.id, :value)
      )
      json = Itil::CustomFormFieldBlueprint.render_as_hash(c_field, view: :central_heavy_fields)
      expect(json.keys.map(&:to_s)).to include(*expected_keys)
    end

    it 'should not contain bo_api_name inside field_options if field is a custom text field' do
      custom_text_field = create_custom_field('change', { field_type: 'custom_text' })
      hash = Itil::CustomFormFieldBlueprint.render_as_hash(custom_text_field, view: :config_export)
      expect(hash[:field_options]['bo_api_name']).to be_nil
    end

    it 'should not contain bo_api_name inside field_options if field is a default lookup field with conditions' do
      conditions = [{"name":'location_id', "operator":'is', "value":'1'}, {"name":'department_id', "operator":'is', "value":'null', "display_name":'HR'}]
      lookup_field = create_change_lookup_field(data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users], condition: conditions)
      hash = Itil::CustomFormFieldBlueprint.render_as_hash(lookup_field, view: :config_export)
      expect(hash[:field_options]['bo_api_name']).to be_nil
      expect(hash[:field_options]['conditions'].size).to be(2)
    end

    it 'should not contain bo_api_name inside field_options if field is a default lookup field without conditions' do
      lookup_field = create_change_lookup_field(data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users])
      hash = Itil::CustomFormFieldBlueprint.render_as_hash(lookup_field, view: :config_export)
      expect(hash[:field_options]['bo_api_name']).to be_nil
      expect(hash[:field_options]['conditions']).to be_nil
    end

    it 'should contain bo_api_name inside field_options if field is custom BO lookup field with conditions' do
      local_ent_data = dummy_lego_entity_data(
        form_options: {
          'fs_identity_fields' => 'identity',
          'unique_attributes' => 'name'
        }
      )
      local_ent_data['workspace_id'] = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
      test_bo = create_business_object(local_ent_data)
      identity_field = dummy_entity_field_data(name: 'identity', label: 'identity', type: 'TEXT', position: 2, hint: "#{test_bo.api_name}::identity")
      local_ent_data['fields'] ||= [identity_field]
      local_entity = Lego::LegoEntity.new(local_ent_data)

      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      conditions = [{'parent_value': 'change_fields', 'name': 'identity', 'operator': 'is', 'value': 'subject'}]
      bo_lookup_field = create_change_lookup_field({ data_source: "bo_#{test_bo.id}", bo_id: test_bo.id, condition: conditions })
      hash = Itil::CustomFormFieldBlueprint.render_as_hash(bo_lookup_field, view: :config_export)
      expect(hash[:field_options]['bo_api_name']).to eql test_bo.entity_api_name
      expect(hash[:field_options]['conditions'].size).to be(1)
    end

    it 'should contain bo_api_name inside field_options if field is custom BO lookup field without conditions' do
      local_ent_data = dummy_lego_entity_data(
        form_options: {
          'fs_identity_fields' => 'identity',
          'unique_attributes' => 'name'
        }
      )
      local_ent_data['workspace_id'] = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
      test_bo = create_business_object(local_ent_data)
      identity_field = dummy_entity_field_data(name: 'identity', label: 'identity', type: 'TEXT', position: 2, hint: "#{test_bo.api_name}::identity")
      local_ent_data['fields'] ||= [identity_field]
      local_entity = Lego::LegoEntity.new(local_ent_data)

      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      bo_lookup_field = create_change_lookup_field({ data_source: "bo_#{test_bo.id}", bo_id: test_bo.id})
      hash = Itil::CustomFormFieldBlueprint.render_as_hash(bo_lookup_field, view: :config_export)
      expect(hash[:field_options]['bo_api_name']).to eql test_bo.entity_api_name
      expect(hash[:field_options]['conditions'].size).to be(0)
    end

  end

  def mock_picklist_values(p_id, mock_method)
    picklist_values_array = []
    mock_values = [1, 2, nil, 4, 5]
    (1..5).each do |num|
      picklist_value = FactoryBot.build_stubbed(
        :itil_picklist_value,
        pickable_id: p_id,
        pickable_type: 'Itil::CustomFormField',
        position: num,
        value: Faker::Lorem.characters(number: 30),
        account_id: @account.id,
        display_id: num
      )
      allow(picklist_value).to receive(mock_method).and_return(mock_values[num - 1])
      picklist_values_array.push(picklist_value)
    end
    picklist_values_array
  end
end

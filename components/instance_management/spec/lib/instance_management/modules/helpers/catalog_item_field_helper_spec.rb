# frozen_string_literal: true
require 'spec_helper'
require Rails.root.join('components/service_catalog/spec/helpers/shared_fields_helper.rb')
RSpec.describe InstanceManagement::Modules::Helpers::CatalogItemFieldHelper do
  include Catalog::ItemHelper
  include SharedFieldsHelper

  let(:helper) { Class.new { include InstanceManagement::Modules::Helpers::CatalogItemFieldHelper }.new }

  it 'should transform name without account id suffix' do
    allow(helper).to receive(:source_account_id).and_return(1234)
    field_name = 'test_field'
    transformed_name = helper.safe_send(:transform_name, field_name)
    expect(transformed_name).to eq("test_field_#{Account.current.id}")
  end

  it 'should transform name with account id suffix' do
    allow(helper).to receive(:source_account_id).and_return(1234)
    field_name = 'test_field_1234'
    transformed_name = helper.safe_send(:transform_name, field_name)
    expect(transformed_name).to eq("test_field_#{Account.current.id}")
  end

  it 'should fetch field id if field is present' do
    item = create_service_item_with_custom_dropdown_fields(Workspace.current.catalog_categories.sample.id)
    field_id = helper.safe_send(:fetch_field_id, item.fields.first, {})
    expect(field_id).to eq(item.fields.first.id)
  end

  it 'should fetch field id if field is not present and field attributes is derived' do
    field_id = helper.safe_send(:fetch_field_id, nil, { derived: true, reference: { field_id: 'dummy' }})
    expect(field_id).to eq('dummy')
  end

  it 'should fetch field id if field is not present and field attributes is not derived' do
    field_id = helper.safe_send(:fetch_field_id, nil, {})
    expect(field_id).to match(/\A[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}\z/i)
  end

  it 'should fetch api name mapper when choices are blank' do
    mapper = helper.safe_send(:fetch_api_name_mapper, nil, {})
    expect(mapper).to eq({})
  end

  it 'should fetch api name mapper when choices are present and field is present' do
    item = create_service_item_with_custom_dropdown_fields(Workspace.current.catalog_categories.sample.id)
    mapper = helper.safe_send(:fetch_api_name_mapper, item.fields.first, { choices: 'dummy' })
    expect(mapper).to eq(item.fields.first.choices.index_by(&:internal_name))
  end

  it 'should fetch api name mapper when choices are present and field is not present and field attributes are derived' do
    reference_form = Workspace.current.service_catalog_reference_form
    shared_field = reference_form.create_field(type: 1003, label: Faker::Name.name, required: false, field_options: construct_create_field_params(field_type: :custom_dropdown)[:field_options], choices: [{ value: Faker::Name.name, position: 1 }, { value: Faker::Name.name, position: 2 }])
    allow(helper).to receive(:reference_form).and_return(reference_form)
    mapper = helper.safe_send(:fetch_api_name_mapper, nil, { choices: 'dummy', derived: true, reference: { field_id: shared_field.id }})
    expect(mapper.keys).to eq(shared_field.choices.index_by(&:internal_name).keys)
  end

  it 'should fetch api name mapper when choices are present and field is not present and field attributes is not derived' do
    mapper = helper.safe_send(:fetch_api_name_mapper, nil, { choices: 'dummy' })
    expect(mapper).to eq({})
  end

  it 'should build choices for updating existing nested field' do
    model_hash = { choices: [{ value: 'one', position: 1, internal_name: 'one_1' }, { value: 'two', position: 2, internal_name: 'two_2' }] }
    api_name_mapper = { 'one_1' => double("Choice1", id: 'abc'), 'two_2' => double("Choice2", id: 'def'), 'three_3' => double("Choice3", id: 'pqr') }
    choice_hash = helper.safe_send(:build_choices, model_hash, api_name_mapper, true)
    expect(choice_hash.last).to eq({ id: "pqr", internal_name: "three_3", _destroy: true })
  end

  it 'should build choices for updating existing dropdown field' do
    model_hash = { choices: [{ value: 'one', position: 1, internal_name: 'one_1' }, { value: 'two', position: 2, internal_name: 'two_2' }] }
    api_name_mapper = { 'one_1' => double("Choice1", id: 'abc'), 'two_2' => double("Choice2", id: 'def'), 'three_3' => double("Choice3", id: 'pqr', value: 'three', position: 3) }
    choice_hash = helper.safe_send(:build_choices, model_hash, api_name_mapper, false)
    expect(choice_hash.last).to eq({ id: "pqr", internal_name: "three_3", value: 'three', position: 3 })
  end

  it 'should build nested field that is derived' do
    allow(helper).to receive(:source_account_id).and_return(1234)
    allow(helper).to receive(:resolve_derived_field).and_return(nil)
    allow(helper).to receive(:find_config_by_api_name).and_return(nil)
    reference_form = Workspace.current.service_catalog_reference_form
    reference_form.fields = [get_field({ type: :nested_field })]
    reference_form.save!
    shared_field = reference_form.fields.last
    shared_fields = { shared_field.api_name => shared_field.id }
    field_attr = Catalog::ItemFormFieldBlueprint.render_as_hash(shared_field, view: :config_export)[:fields].first
    field_attr[:derived] = true
    field_attr[:reference] = { field_options: { im_api_name: shared_field.api_name }}
    helper.safe_send(:build_nested_fields, field_attr, nil, shared_fields)
  end

  context 'pre population value resolution' do

    it 'should call resolve pre population when prepopulation value is present' do
      field_attributes = { field_options: { prepopulation_value: '{{requester.first_name}}' }}
      expect(helper).to receive(:resolve_pre_population).and_call_original
      expect(helper).to receive(:resolve).and_return(1)
      helper.send(:resolve_field_options, field_attributes)
      expect(field_attributes[:field_options][:prepopulation_value]).to eq('{{requester.first_name}}')
    end

    it 'invalid prepopulation' do
      field_attributes = { field_options: { prepopulation_value: '{{requester.invalid}}' }}
      expect(helper).to receive(:resolve_pre_population).and_call_original
      expect(helper).to receive(:resolve).and_return(nil)
      helper.send(:resolve_field_options, field_attributes)
    end

    it 'should call resolve pre population when prepopulation value is present' do
      field_attributes = { field_options: { prepopulation_value: '{{invalid.invalid}}' }}
      expect(helper).to receive(:resolve_pre_population).and_call_original
      expect_any_instance_of(UserFields::Service).to receive(:extract_requester_field_identifier).and_return(nil)
      expect(helper).not_to receive(:resolve)
      helper.send(:resolve_field_options, field_attributes)
    end

    it 'invalid resolved id' do
      field_attributes = { field_options: { prepopulation_value: '{{requester.invalid}}' }}
      expect(helper).to receive(:resolve_pre_population).and_call_original
      expect(helper).to receive(:resolve).and_return(-1)
      helper.send(:resolve_field_options, field_attributes)
    end
    it 'should call resolve pre population when prepopulation value is present' do
      field_attributes = { field_options: { prepopulation_value: '{{requester.first_name}}' }}
      allow(field_attributes).to receive(:dig).and_return(nil)
      expect(helper).to receive(:resolve_pre_population).and_call_original
      expect(helper).not_to receive(:resolve)
      helper.send(:resolve_field_options, field_attributes)
    end

    it 'should skip resolution for virtual field location_name and keep prepopulation_value unchanged' do
      field_attributes = { field_options: { prepopulation_value: '{{requester.location_name}}' }}
      expect(helper).to receive(:resolve_pre_population).and_call_original
      expect(helper).not_to receive(:resolve)
      helper.send(:resolve_field_options, field_attributes)
      expect(field_attributes[:field_options][:prepopulation_value]).to eq('{{requester.location_name}}')
    end

    it 'should skip resolution for virtual field department and keep prepopulation_value unchanged' do
      field_attributes = { field_options: { prepopulation_value: '{{requester.department}}' }}
      expect(helper).to receive(:resolve_pre_population).and_call_original
      expect(helper).not_to receive(:resolve)
      helper.send(:resolve_field_options, field_attributes)
      expect(field_attributes[:field_options][:prepopulation_value]).to eq('{{requester.department}}')
    end
  end
end

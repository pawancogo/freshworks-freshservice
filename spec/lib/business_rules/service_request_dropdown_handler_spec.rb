# frozen_string_literal: true
require 'spec_helper'

describe BusinessRules::ServiceRequestDropdownHandler do
  include Catalog::ItemHelper

  let(:dd_handler) { BusinessRules::ServiceRequestDropdownHandler.new(@service_request) }

  before_all do
    @account = @account.make_current
    ActsAsTenant.current_tenant = @account
    @category = create_service_category
    category_id = @category.id
    @service_request = create_service_request

    # dropdown
    @dropdown_service_item = create_service_item_with_custom_dropdown_fields_with_custom_choices(category_id, {label_value: 'custom_drop_down' , choices: dropdown_choices(5)})
    @dropdown_requested_item = create_catalog_requested_item(@service_request.id, @dropdown_service_item.id, 1)

    # multiselect
    @multiselect_service_item = create_service_item_with_multiselect_dropdown_field(category_id, {label: 'multi_select_drop_down', choices: dropdown_choices(5)})
    @multiselect_requested_item = create_catalog_requested_item(@service_request.id, @multiselect_service_item.id, 1)

    # multiselect lookup
    @multiselect_lookup_service_item = create_service_item_with_multiselect_lookup_field(category_id)
    @multiselect_lookup_requested_item = create_catalog_requested_item(@service_request.id, @multiselect_lookup_service_item.id, 1)

    # lookup
    @lookup_service_item = create_service_item_with_lookup_fields(category_id)
    @lookup_requested_item = create_catalog_requested_item(@service_request.id, @lookup_service_item.id, 1)

    # nested dropdown
    @nested_dropdown_service_item = create_service_item_with_custom_nested_fields(category_id, {label_value: 'nested_drop_down'})
    @nested_dropdown_requested_item = create_catalog_requested_item(@service_request.id, @nested_dropdown_service_item.id, 1)

    @service_request.update({ requested_catalog_items: [
      @dropdown_requested_item,
      @multiselect_requested_item,
      @multiselect_lookup_requested_item,
      @lookup_requested_item,
      @nested_dropdown_requested_item
    ]})
    @service_request.reload
  end

  context 'ServiceRequestDropdownHandler - normal dropdown' do
    it '#dd_field_type should give the correct dropdown field type' do
      result = dd_handler.dd_field_type(@dropdown_requested_item.item.fields.first.name, @dropdown_requested_item)
      expect(result).to eq(BusinessRules::Constants::DROPDOWN_FIELD_TYPES_BY_VALUE[:dropdown])
    end

    it '#dd_value should return value of the dropdown field' do
      field_name = @dropdown_requested_item.item.fields.first.name
      field_value = '1'
      allow_any_instance_of(Catalog::RequestedItem).to receive(:custom_field_values).and_return({field_name => field_value})
      result = dd_handler.dd_value(field_name, BusinessRules::Constants::DROPDOWN_FIELD_TYPES_BY_VALUE[:dropdown], @dropdown_requested_item)
      expect(result).to eq('1')
    end
  end

  context 'ServiceRequestDropdownHandler - multidropdown dropdown' do
    it '#dd_field_type should give the correct multidropdown field type' do
      result = dd_handler.dd_field_type(@multiselect_requested_item.item.fields.first.name, @multiselect_requested_item)
      expect(result).to eq(BusinessRules::Constants::DROPDOWN_FIELD_TYPES_BY_VALUE[:multiselect_dropdown])
    end

    it '#dd_value should return value of the multidropdown field' do
      field_name = @multiselect_requested_item.item.fields.first.name
      field_value = [{id: '1', name: '1'}, {id: '2', name: '2'}, {id: '3', name: '3'}]
      allow_any_instance_of(Catalog::RequestedItem).to receive(:custom_field_values).and_return({field_name => field_value})
      result = dd_handler.dd_value(field_name, BusinessRules::Constants::DROPDOWN_FIELD_TYPES_BY_VALUE[:multiselect_dropdown], @multiselect_requested_item)
      expect(result).to eq(%w(1 2 3))
    end
  end

  context 'ServiceRequestDropdownHandler - multiselect lookup' do
    it '#dd_field_type should give the correct multiselect lookup field type' do
      result = dd_handler.dd_field_type(@multiselect_lookup_requested_item.item.fields.first.name, @multiselect_lookup_requested_item)
      expect(result).to eq(BusinessRules::Constants::DROPDOWN_FIELD_TYPES_BY_VALUE[:multiselect_lookup])
    end

    it '#dd_value should return value of the multiselect lookup field' do
      field_name = @multiselect_lookup_requested_item.item.fields.first.name
      field_value = [{id: 1, name: '1'}, {id: 2, name: '2'}, {id: 3, name: '3'}]
      allow_any_instance_of(Catalog::RequestedItem).to receive(:custom_field_values).and_return({field_name => field_value})
      result = dd_handler.dd_value(field_name, BusinessRules::Constants::DROPDOWN_FIELD_TYPES_BY_VALUE[:multiselect_lookup], @multiselect_lookup_requested_item)
      expect(result).to eq([1, 2, 3])
    end

    it '#configured_dd_value? should return true if value configured when property = populate' do
      result = dd_handler.configured_dd_value?([1, 2], [1, 2, 3], BusinessRules::Constants::DROPDOWN_FIELD_TYPES_BY_VALUE[:multiselect_lookup], :populate)
      expect(result).to eq(true)
    end

    it '#configured_dd_value? should return true if value configured when when property = remove' do
      result = dd_handler.configured_dd_value?([1, 2], [1, 2, 3], BusinessRules::Constants::DROPDOWN_FIELD_TYPES_BY_VALUE[:multiselect_lookup], :remove)
      expect(result).to eq(true)
    end

    it '#reconcile_choices should return the merged list of choices' do
      result = dd_handler.reconcile_choices(BusinessRules::Constants::DROPDOWN_FIELD_TYPES_BY_VALUE[:multiselect_lookup], [1, 2], [3, 4])
      expect(([1, 2, 3, 4] - result).blank?).to eq(true)
    end
  end

  context 'ServiceRequestDropdownHandler - lookup' do
    it '#dd_field_type should give the correct lookup field type' do
      result = dd_handler.dd_field_type(@lookup_requested_item.item.fields.first.name, @lookup_requested_item)
      expect(result).to eq(BusinessRules::Constants::DROPDOWN_FIELD_TYPES_BY_VALUE[:lookup])
    end

    it '#dd_value should return value of the lookup field' do
      field_name = @lookup_requested_item.item.fields.first.name
      field_value = {id: '1', name: '1'}
      allow_any_instance_of(Catalog::RequestedItem).to receive(:custom_field_values).and_return({field_name => field_value})
      result = dd_handler.dd_value(field_name, BusinessRules::Constants::DROPDOWN_FIELD_TYPES_BY_VALUE[:lookup], @lookup_requested_item)
      expect(result).to eq(1)
    end
  end

  context 'ServiceRequestDropdownHandler - nested dropdown' do
    it '#dd_field_type should give the correct nested dropdown field type' do
      result = dd_handler.dd_field_type(@nested_dropdown_requested_item.item.fields.first.name, @nested_dropdown_requested_item)
      expect(result).to eq(BusinessRules::Constants::DROPDOWN_FIELD_TYPES_BY_VALUE[:nested_dropdown])
    end

    it '#dd_value should return value of the nested dropdown field' do
      expected_value = {}
      sr_item = @nested_dropdown_requested_item.item.fields.first
      get_nested_dd_expected_values(sr_item, 1, expected_value)
      custom_field_values = {}
      get_nested_dd_custom_field_values(sr_item, custom_field_values)
      allow_any_instance_of(Catalog::RequestedItem).to receive(:custom_field_values).and_return(custom_field_values)

      result = dd_handler.dd_value(sr_item.name, BusinessRules::Constants::DROPDOWN_FIELD_TYPES_BY_VALUE[:nested_dropdown], @nested_dropdown_requested_item)
      expect(result).to eq(expected_value)
    end
  end

  def dropdown_choices(value)
    value.times.collect do |indx|
      {
        value: (indx + 1).to_s,
        position: indx + 1,
        id: (indx + 1).to_s
      }
    end
  end

  def get_nested_dd_expected_values(sr_item, level, expected_value)
    return unless sr_item
    sr_item.choices.each do |lvl|
      expected_value[level] = lvl.id unless expected_value[level]
      get_nested_dd_expected_values(sr_item.fields.first, level + 1, expected_value)
    end
  end

  def get_nested_dd_custom_field_values(sr_item, custom_field_values)
    return unless sr_item
    custom_field_values[sr_item.name] = sr_item.choices.first.value
    sr_item.fields.each do |lvl|
      get_nested_dd_custom_field_values(lvl, custom_field_values)
    end
  end

  def create_service_item_with_custom_dropdown_fields_with_custom_choices(category_id, options = {})
    item = create_service_item(category_id)
    label = options[:label_value] || Faker::Lorem.sentence(word_count: 3)
    dd_options = {type: :custom_dropdown, label: label, required: options[:required], visible_in_portal: options[:visible_in_portal]}
    dd_options[:choices] = options[:choices] if options[:choices]
    item.fields = [get_field(dd_options)]
    item.save!
    item
  end
end

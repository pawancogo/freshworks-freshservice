# frozen_string_literal: true
require_relative '../../../spec_helper'
RSpec.describe ReferenceForm::DerivedFieldPreferences do
  class TestModel < ApplicationRecord
    self.table_name = 'catalog_item_fields'

    include ReferenceForm::DerivedFieldPreferences

    attr_accessor :derived, :field_options, :reference, :placeholder, :required, :deleted

    OVERRIDABLE_FIELD_OPTIONS = %w(required_for_create visible_in_portal visible_in_public visible_in_agent_portal requester_can_edit required_for_closure displayed_to_requester).freeze
    OVERRIDABLE_ATTRIBUTES = %w(placeholder required deleted)
    DEFAULT_OPTION_OVERRIDE = %w(im_api_name derived_option_preferences derived_attribute_preferences)
    DEFAULT_ATTRIBUTE_OVERRIDE = []

    def initialize(attributes = nil)
      super(attributes) if attributes.is_a?(Hash) && attributes.keys.any? { |k| k.to_s.in?(%w[id label name]) }
      if attributes.is_a?(Hash)
        @derived = attributes[:derived]
        @field_options = attributes[:field_options]
        @reference = attributes[:reference]
        @placeholder = attributes[:placeholder]
        @required = attributes[:required]
        @deleted = attributes[:deleted]
      end
    end

    def placeholder
      override_applicable? ? fetch_override(:placeholder) : super
    end
  end

  it 'should run the set_option_preferences and set option preferneces' do
    field_options = { 'im_api_name' => 'test_derived_name', 'required_for_create' => true, 'visible_in_portal' => true }
    reference = { 'field_options' => { 'im_api_name' => 'test_reference_name', 'required_for_create' => true, 'visible_in_portal' => false }}
    test_model = TestModel.new(derived: true, field_options: field_options, reference: reference)
    test_model.safe_send(:set_option_preferences)
    expect(test_model.field_options['derived_option_preferences']).to eq((TestModel::DEFAULT_OPTION_OVERRIDE + ['visible_in_portal']).to_json)
  end

  it 'should run the set_option_preferences and set default option preferneces when reference is not present' do
    field_options = { 'im_api_name' => 'test_derived_name', 'required_for_create' => true, 'visible_in_portal' => true }
    test_model = TestModel.new(derived: true, field_options: field_options, reference: {})
    test_model.safe_send(:set_option_preferences)
    expect(test_model.field_options['derived_option_preferences']).to eq((TestModel::DEFAULT_OPTION_OVERRIDE).to_json)
  end

  it 'should run the set_attribute_preferences and set attribute preferneces' do
    reference_attributes = { 'placeholder' => 'reference placeholder', 'required' => true, 'deleted' => false }
    reference = { 'field_options' => { 'im_api_name' => 'test_reference_name', 'reference_attributes' => reference_attributes.to_json }}
    test_model = TestModel.new(derived: true, field_options: { 'im_api_name' => 'test_derived_name' }, reference: reference, placeholder: 'derived placeholder', required: false, deleted: false)
    test_model.safe_send(:set_attribute_preferences)
    expect(test_model.field_options['derived_attribute_preferences']).to eq(%w(placeholder required).to_json)
    expect(test_model.placeholder).to eq('derived placeholder')
  end

  it 'should run the set_attribute_preferences and set default attribute preferneces when reference is not present' do
    test_model = TestModel.new(derived: true, field_options: { 'im_api_name' => 'test_derived_name' }, reference: {}, placeholder: 'derived placeholder', required: false, deleted: false)
    test_model.safe_send(:set_attribute_preferences)
    expect(test_model.field_options['derived_attribute_preferences']).to eq([].to_json)
  end
end

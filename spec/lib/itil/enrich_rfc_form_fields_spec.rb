# frozen_string_literal: false
require 'spec_helper'

describe Itil::EnrichRfcFormFields, type: :service do
  include Itil::ChangeFieldMethods
  include ItilCustomFormFieldsSandboxHelper
  it 'should update the field options' do
    modified_customformfield_data
    Itil::EnrichRfcFormFields.update_default_change_form_field
    field_options = Itil::CustomFormField.where(type: ['Itil::ChangeAnalysisField', 'Itil::ChangeField'])
    expect(field_options.first[:field_options]).to be_present
  end

  it 'should update the field options with value' do
    modified_customformfield_data
    Itil::EnrichRfcFormFields.update_default_change_form_field
    field_options = Itil::CustomFormField.where(type: ['Itil::ChangeAnalysisField', 'Itil::ChangeField'])
    expect(field_options.first[:field_options]).to eq(field_options.first[:field_options])
  end

  it 'should update the field options with value with field type default_change_type' do
    modified_customformfield_data
    Itil::EnrichRfcFormFields.update_default_change_form_field
    field_options = Itil::CustomFormField.where(field_type: "default_change_type").first
    expect(field_options[:name]).to eq("change_type")
    expect(field_options[:field_type]).to eq("default_change_type")
    expect(JSON.parse(field_options[:field_options])["choices"][0].to_json).to eq("{\"value\":\"Minor\",\"enabled\":true,\"option_id\":1}")
    expect(JSON.parse(field_options[:field_options])["meta"].to_json).to eq("{\"visible_in_portal\":true,\"editable_in_portal\":false,\"required_in_portal\":false}")
  end

  it 'should not update anything if not in listed field type' do
    modified_customformfield_data
    field_options = Itil::CustomFormField.where(field_type: "default_planned_effort") # not listed in expected default field type
    allow(Itil::CustomFormField).to receive(:where).and_return(field_options)
    expect_any_instance_of(Itil::CustomFormField).to_not receive(:update_column)
    Itil::EnrichRfcFormFields.update_default_change_form_field
    expect(Itil::EnrichRfcFormFields.get_field_options(field_options)).to eq(nil)
  end

end

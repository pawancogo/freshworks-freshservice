# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe InstanceManagement::Modules::VendorFieldConfiguration, type: :helper, instance_management: true do

  it_should_behave_like :ConfigurationActions, { module_name: 'VendorFieldConfiguration', _partial_status: false, _dependencies: false, global: true }

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  private

  def successful_import_model
    Account.current.vendor_form.create_field(field_data, true)
  end

  def expected_keys
    %i[name label type default deleted required visible editable column_type_blob internal placeholder field_options choices]
  end

  def update_attribute_value
    [:label, Faker::Name.name]
  end

  def new_model_data_from_source
    Account.current.vendor_form.create_field(field_data.merge(name: 'cf_dropdown_field2', label: 'Dropdown Field 2'), true)
  end

  def field_data
    name = Faker::Lorem.word
    choice1_name = Faker::Lorem.word
    choice2_name = Faker::Lorem.word
    {
      name: name,
      label: name,
      type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown],
      default: false,
      deleted: false,
      required: false,
      visible: true,
      editable: true,
      column_type_blob: false,
      internal: true,
      placeholder: Faker::Lorem.word,
      field_options: {},
      choices: [
        {
          internal_name: choice1_name,
          value: choice1_name,
          position: 1
        },
        {
          internal_name: choice2_name,
          value: choice2_name,
          position: 2
        }
      ]
    }
  end

end
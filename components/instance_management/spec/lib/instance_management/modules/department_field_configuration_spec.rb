# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe InstanceManagement::Modules::DepartmentFieldConfiguration, type: :helper, instance_management: true do

  it_should_behave_like :ConfigurationActions, {module_name: 'DepartmentFieldConfiguration', _partial_status: false, _dependencies: false, global: true}

  private

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end
  def successful_import_model
    Account.current.department_forms.last.fields.last
  end

  def expected_keys
    %i[name label type default deleted required visible editable column_type_blob internal placeholder field_options choices]
  end

  def update_attribute_value
    [:label, Faker::Name.name]
  end

  def new_model_data_from_source
    Account.current.department_forms.last.create_field(field_data, true)
  end

  def field_data
    {
      label: Faker::Name.name,
      type: DepartmentFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
      default: false,
      deleted: false,
      required: false,
      visible: true,
      choices: []
    }
  end
end

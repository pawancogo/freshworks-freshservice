# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe InstanceManagement::Modules::RoleConfiguration, instance_management: true do

  include RolesHelper

  it_should_behave_like :ConfigurationActions, {module_name: 'RoleConfiguration', _partial_status: false, _dependencies: false, global: true}

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  private

  def successful_import_model
    Account.current.roles.last
  end

  def expected_keys
    %i[name description default role_type privileges]
  end

  def update_attribute_value
    [:name, Faker::Lorem.characters(number: 3)]
  end

  def new_model_data_from_source
    create_role
  end

  def model_for_api_name(name = nil)
    create_role(name: name, create_new: true)
  end

  def update_api_name_attribute(model)
    model.instance_variable_set(:@central_changes, nil)
    model.update(name: Faker::Name.name)
  end

  def model_scoper
    Account.current.roles
  end
end

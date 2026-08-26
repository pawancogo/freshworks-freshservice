# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe InstanceManagement::Modules::LocationConfiguration, instance_management: true do

  include Cmdb::CmdbTestHelper

  it_should_behave_like :ConfigurationActions, {module_name: 'LocationConfiguration', _partial_status: false, _dependencies: false, global: true}

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  private

  def model_for_api_name(name = nil)
    create_location({name: name})
  end

  def model_scoper
    Account.current.cmdb_locations
  end

  def model_with_same_name(source_name)
    expect { model_for_api_name(source_name) }.to raise_error(ActiveRecord::RecordNotSaved)
  end

  def successful_import_model
    create_location
  end

  def expected_keys
    %i[name email contact_name phone parent_location address]
  end

  def update_attribute_value
    [:name, Faker::Lorem.characters(number: 3)]
  end

  def new_model_data_from_source
    create_location
  end

  def model_dependency_list
    ['Cmdb::Location']
  end

  def new_model_data_with_dependency
    parent_location = create_location
    create_location(parent_id: parent_location.id)
  end
end

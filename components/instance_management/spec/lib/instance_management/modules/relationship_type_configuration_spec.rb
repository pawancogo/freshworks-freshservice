# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe InstanceManagement::Modules::RelationshipTypeConfiguration, instance_management: true do

  it_should_behave_like :ConfigurationActions, {module_name: 'RelationshipTypeConfiguration', _partial_status: false, _dependencies: false, global: true, delete_case: false, same_name_case: false}

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  private

  def model_for_api_name(relationship_name = Faker::Name.name)
    relationship_type = FactoryBot.build(:cmdb_relationship_type, account_id: Account.current.id, forward_relationship: relationship_name, backward_relationship: relationship_name)
    relationship_type.save
    relationship_type
  end

  def update_api_name_attribute(model)
    model.update(forward_relationship: Faker::Name.name)
  end

  def api_name_attribute
    :forward_relationship
  end

  def model_scoper
    Account.current.relationship_types
  end

  def successful_import_model
    Account.current.relationship_types.last
  end

  def expected_keys
    %i[forward_relationship backward_relationship description is_default additional_info]
  end

  def update_attribute_value
    [:description, Faker::Lorem.sentence]
  end

  def new_model_data_from_source
    relationship_type = FactoryBot.build(:cmdb_relationship_type, account_id: Account.current.id)
    relationship_type.save
    relationship_type
  end

  def max_name_length
    114
  end
end
# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe InstanceManagement::Modules::UserFieldGroupConfiguration, instance_management: true do

  include ContactFieldsHelper
  include RolesHelper

  it_should_behave_like :ConfigurationActions, {module_name: 'UserFieldGroupConfiguration', _partial_status: false, _dependencies: false, global: true}

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  it 'should return construct_hyperlink' do
    expect(subject.send(:construct_hyperlink, nil)).to eql('/admin/user_fields')
  end

  private

  def successful_import_model
    additional_information_group || create_user_field_group
  end

  def expected_keys
    %i[name label default visibility view_access_roles_api_names edit_access_roles_api_names]
  end

  def update_attribute_value
    [:label, Faker::Name.name]
  end

  def new_model_data_from_source
    create_user_field_group
  end

  def additional_information_group
    Account.current.user_field_groups.where(api_name: 'additional_information').last
  end

  def create_user_field_group
    Account.current.user_field_groups.create(label: Faker::Name.name, visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [admin_role.id], edit_access_role_ids: [admin_role.id])
  end

  def admin_role
    Account.current.admin_roles.first || create_role({ role_type: Role::ROLE_TYPES[:admin] })
  end

  def model_for_api_name(label = nil)
    Account.current.user_field_groups.create(label: label || Faker::Name.name, visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [admin_role.id], edit_access_role_ids: [admin_role.id])
  end

  def model_scoper
    Account.current.user_field_groups
  end

  def update_api_name_attribute(model)
    model.update(label: Faker::Name.name)
  end

  def api_name_attribute
    :label
  end
end

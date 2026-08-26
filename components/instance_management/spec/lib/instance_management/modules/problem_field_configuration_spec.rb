# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe InstanceManagement::Modules::ProblemFieldConfiguration, instance_management: true do

  include Itil::ChangeHelper
  include Itil::AdminHelper

  it_should_behave_like :ConfigurationActions, {module_name: 'ProblemFieldConfiguration', _partial_status: false, _dependencies: false, global: true}
  it_should_behave_like :ConfigurationActions, {module_name: 'ProblemFieldConfiguration', _partial_status: false, _dependencies: false, global: false}

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  it 'should find status config by api_name' do
    @account = Account.current
    module_handler = InstanceManagement::Modules::ProblemFieldConfiguration.new
    value = module_handler.find_child_config_by_api_name(:ProblemPicklistConfiguration, :random, Workspace.current)
    expect(value).to be_nil

    value = module_handler.find_child_config_by_api_name(:ProblemFieldStatusConfiguration, :random, Workspace.current)
    expect(value).to be_nil
  end

  private

  def successful_import_model
    create_custom_field('problem', {field_type: 'custom_number', workspace_id: @source_workspace.display_id })
  end

  def expected_keys
    %i[label label_in_portal description field_type position required visible_in_portal editable_in_portal required_in_portal required_for_closure state default deleted field_options type name workspace_api_name ws_field_mappings api_name active]
  end

  def update_attribute_value
    [:label, Faker::Name.name]
  end

  def new_model_data_from_source
    create_custom_field('problem', {field_type: 'custom_number', workspace_id: @source_workspace.display_id })
  end

  def all_import_models
    @account = Account.current
    create_problem_fields(@source_workspace.display_id)
    @source_workspace.problem_fields
  end

  def create_problem_fields(workspace_id)
    create_custom_field('problem', {field_type: 'custom_text', workspace_id: workspace_id })
    create_custom_field('problem', {field_type: 'custom_dropdown', workspace_id: workspace_id })
    create_custom_field('problem', {field_type: 'custom_date', workspace_id: workspace_id })
    create_custom_field('problem', {field_type: 'nested_field', workspace_id: workspace_id })
    create_custom_field('problem', {field_type: 'custom_paragraph', workspace_id: workspace_id })
    create_custom_field('problem', {field_type: 'custom_decimal', workspace_id: workspace_id })
    create_custom_field('problem', {field_type: 'custom_checkbox', workspace_id: workspace_id })
    create_custom_field('problem', {field_type: 'custom_number', workspace_id: workspace_id })
  end

  def model_for_api_name(label = Faker::Name.name)
    create_custom_field('problem', { account_id: Account.current.id, label: label, field_type: 'custom_dropdown', workspace_id: Workspace.current.display_id, picklist_values_attributes: [{value: Faker::Name.name}] })
  end

  def model_scoper
    Account.current.problem_fields.where(workspace_id: Workspace.current.display_id)
  end

  def api_name_attribute
    :label
  end

  def max_name_length
    50
  end
end

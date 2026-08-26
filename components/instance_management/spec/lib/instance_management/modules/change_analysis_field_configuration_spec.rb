# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe InstanceManagement::Modules::ChangeAnalysisFieldConfiguration, instance_management: true do

  include Itil::ChangeHelper
  include Itil::AdminHelper

  before_all do
    Account.current.change_planning_fields.where(field_type: "planning_field").destroy_all
  end

  it_should_behave_like :ConfigurationActions, {module_name: 'ChangeAnalysisFieldConfiguration', _partial_status: false, _dependencies: false, global: true}
  it_should_behave_like :ConfigurationActions, {module_name: 'ChangeAnalysisFieldConfiguration', _partial_status: false, _dependencies: false, global: false}

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  describe 'post import' do
    it 'should clear cache in workspace context' do
      allow(Workspace.current).to(receive(:clear_change_planning_fields_from_cache))
      InstanceManagement::Modules::ChangeAnalysisFieldConfiguration.new.post_import_changes
      expect(Workspace.current).to(have_received(:clear_change_planning_fields_from_cache))
    end
  end

  private

  def successful_import_model
    field = @source_workspace.change_planning_fields.last
    field || create_change_planning_field(workspace_id: @source_workspace.display_id)
  end

  def expected_keys
    %i[label label_in_portal description field_type position required visible_in_portal editable_in_portal required_in_portal required_for_closure state default deleted field_options type name workspace_api_name ws_field_mappings api_name active]
  end

  def update_attribute_value
    [:label, Faker::Name.name]
  end

  def new_model_data_from_source
    Itil::ChangeAnalysisField.where(field_type: "planning_field", id: @source_account.id).destroy_all
    @source_account.reload
    Account.current.reload
    create_change_planning_field(account: @source_account, workspace_id: @source_workspace.display_id)
  end

  def model_for_api_name(label = Faker::Name.name)
    create_change_planning_field(label: label)
  end

  def model_scoper
    Account.current.change_planning_fields.where(workspace_id: Workspace.current.display_id)
  end

  def api_name_attribute
    :label
  end

  def max_name_length
    50
  end
end

# frozen_string_literal: true
require_relative('../../../spec_helper')

RSpec.describe InstanceManagement::Modules::BusinessCalendarConfiguration, instance_management: true do
  include BusinessCalendarsHelper
  include GroupHelper
  include TicketHelper
  include WorkspaceHelper

  before(:each) do
    delete_all_business_calendar_except_default
  end

  before(:each) do
    @account = @source_account
    @account.all_ticket_fields_from_cache.each do |field|
      field.workspace.make_current
      field.safe_send(:populate_configuration)
    end
  end

  it_should_behave_like :ConfigurationActions, {module_name: 'BusinessCalendarConfiguration', _partial_status: false, _dependencies: false, global: true}

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  private

  def successful_import_model
    create_new_bh
  end

  def expected_keys
    %i[name description is_default business_time_data condition_data version time_zone holiday_data deleted business_calendar_policies_attributes]
  end

  def update_attribute_value
    [:name, Faker::Name.name]
  end

  def new_model_data_from_source
    create_new_bh
  end

  def create_new_bh
    group = create_group(@account)
    text_field = create_custom_text_field.name

    create_business_calendar({condition_data: {all: [{name: text_field , operator: 'is', value: 'test', field_type: 'custom_text', evaluate_on: 'ticket'},
                              {name: 'group_id' , operator: 'is', value: group.id, evaluate_on: 'ticket'}]}.to_json})
  end

  def model_dependency_list
    ['Group']
  end

  def new_model_data_with_dependency
    workspace = Workspace.current
    group = create_group(Account.current)
    drop = create_dropdown_field({ account: Account.current, workspace_id: workspace.display_id })
    create_ticket_field_mapping(Account.current.id, { workspace_id: workspace.display_id })
    Workspace.primary_workspace.make_current
    clear_ws_ticket_field_cache(workspace)
    create_business_calendar({account: Account.current, condition_data: {all: [{name: drop.name , operator: 'is', value: drop.picklist_values&.first&.value, field_type: 'custom_dropdown', evaluate_on: 'ticket'},
                              {name: 'group_id' , operator: 'is', value: group.id, evaluate_on: 'ticket'}]}.to_json})
  end

  def model_for_api_name(name = nil)
    workspace = Workspace.current
    group = create_group(Account.current)
    drop = create_dropdown_field({ account: Account.current, workspace_id: workspace.display_id })
    create_ticket_field_mapping(Account.current.id, { workspace_id: workspace.display_id })
    Workspace.primary_workspace.make_current
    clear_ws_ticket_field_cache(workspace)
    name_update = name ? name : Faker::Name.name
    create_business_calendar({ account: Account.current, name: name, condition_data: {}.to_json })
  end

  def model_scoper
    BusinessCalendar.where(workspace_id: Workspace.current.display_id)
  end
end

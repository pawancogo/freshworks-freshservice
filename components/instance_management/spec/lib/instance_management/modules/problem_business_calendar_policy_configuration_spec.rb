# frozen_string_literal: true
require_relative('../../../spec_helper')

RSpec.describe InstanceManagement::Modules::ProblemBusinessCalendarPolicyConfiguration, instance_management: true do
  include BusinessCalendarsHelper
  include BusinessCalendarPolicyHelper
  include GroupHelper
  include WorkspaceHelper
  include Itil::ProblemHelper

  it_should_behave_like :ConfigurationActions, { module_name: 'ProblemBusinessCalendarPolicyConfiguration', _partial_status: false, _dependencies: false, global: true }

  it 'should return construct_hyperlink' do
    model = double(workspace_id: 1, id: 1)
    expect(subject.send(:construct_hyperlink, model)).to eql("/ws/#{model.workspace_id}/admin/business_calendars?edit_policy=#{model.id}")
  end

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  private

  def successful_import_model
    business_calendar_policy
  end

  def update_attribute_value
    [:name, Faker::Name.name]
  end

  def new_model_data_from_source
    business_calendar_policy
  end

  def expected_keys
    %i[name description position data module_type business_calendar_api_name]
  end

  def model_dependency_list
    %w[Itil::Department Itil::ProblemField]
  end

  def business_calendar_policy
    prev_account = @account = Account.current
    bh_name = Faker::Name.name
    @account = @target_account.make_current
    @target_workspace.make_current
    bc = @target_account.business_calendar.find_by(name: bh_name) || create_business_calendar(name: bh_name)
    bc.workspace_id = @target_workspace.display_id
    bc.save
    @account = @source_account.make_current
    @source_workspace.make_current
    bc = @source_account.business_calendar.find_by(name: bh_name) || create_business_calendar(name: bh_name)
    bc.safe_send(:populate_configuration)
    department = account.departments.first
    text_field = create_problem_text_field(@source_workspace.display_id)
    Itil::CustomFormFieldWsMapping.where(workspace_id: @source_workspace.display_id).delete_all
    create_pcr_field_mapping(account.id, { workspace_id: @source_workspace.display_id, type: 'Itil::ProblemField' })
    policy_param = business_calendar_policy_param({ module_type: 'problem', business_calendar_id: bc.id, conditions: { all: [
      { name: 'department_id', operator: 'is', value: department.id },
      { name: text_field.name, operator: 'is', value: 'test' }
    ]
    } })
    policy = create_business_calendar_policy(policy_param)
    prev_account.make_current
    policy
  end

  def model_for_api_name(name = nil)
    prev_account = @account = Account.current
    bh_name = Faker::Name.name
    @account = @target_account.make_current
    @target_workspace.make_current
    bc = @target_account.business_calendar.find_by(name: bh_name) || create_business_calendar(name: bh_name)
    bc.workspace_id = @target_workspace.display_id
    bc.save
    @account = @source_account.make_current
    @source_workspace.make_current
    bc = @source_account.business_calendar.find_by(name: bh_name) || create_business_calendar(name: bh_name)
    bc.safe_send(:populate_configuration)

    policy_param = business_calendar_policy_param({ module_type: 'problem', business_calendar_id: bc.id, name: name })
    policy = create_business_calendar_policy(policy_param)
    prev_account.make_current
    policy
  end

  def model_scoper
    BusinessCalendarPolicy.where(workspace_id: Workspace.current.display_id, module_type: BusinessCalendarPolicy::MODULE_TYPES[:problem])
  end
end

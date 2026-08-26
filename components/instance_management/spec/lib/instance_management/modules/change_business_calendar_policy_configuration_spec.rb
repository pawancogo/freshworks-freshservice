# frozen_string_literal: true
require_relative('../../../spec_helper')

RSpec.describe InstanceManagement::Modules::ChangeBusinessCalendarPolicyConfiguration, instance_management: true do
  include BusinessCalendarsHelper
  include BusinessCalendarPolicyHelper
  include GroupHelper
  include WorkspaceHelper
  include Itil::ChangeHelper

  before(:each) do
    delete_all_business_calendar_except_default
  end

  it_should_behave_like :ConfigurationActions, { module_name: 'ChangeBusinessCalendarPolicyConfiguration', _partial_status: false, _dependencies: false, global: true }

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  it "should return field_choice_module_type" do
    module_handler = InstanceManagement::Modules::ChangeBusinessCalendarPolicyConfiguration.new
    expect(module_handler.send(:field_choice_module_type)).to eq(:ChangePicklistConfiguration)
  end

  private

  def successful_import_model
    create_new_bhp
  end

  def expected_keys
    %i[name description position data module_type business_calendar_api_name]
  end

  def update_attribute_value
    [:name, Faker::Name.name]
  end

  def new_model_data_from_source
    create_new_bhp
  end

  def create_new_bhp(name = nil)
    previous_account = @account = Account.current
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

    # allow_any_instance_of(InstanceManagement::Modules::ChangeBusinessCalendarPolicyConfiguration).to receive(:resolve).with(:BusinessCalendarConfiguration, bc.api_name).and_return(bc.id)
    policy_param = business_calendar_policy_param({ module_type: 'change', business_calendar_id: bc.id, name: name })
    policy = create_business_calendar_policy(policy_param)
    previous_account.make_current
    policy
  end

  def model_for_api_name(name = nil)
    create_new_bhp(name)
  end

  def model_scoper
    BusinessCalendarPolicy.where(workspace_id: Workspace.current.display_id, module_type: BusinessCalendarPolicy::MODULE_TYPES[:change])
  end
end

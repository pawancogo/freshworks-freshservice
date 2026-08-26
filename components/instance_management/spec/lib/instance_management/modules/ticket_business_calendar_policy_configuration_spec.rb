# frozen_string_literal: true
require_relative('../../../spec_helper')

RSpec.describe InstanceManagement::Modules::TicketBusinessCalendarPolicyConfiguration, instance_management: true do
  include BusinessCalendarsHelper
  include BusinessCalendarPolicyHelper
  include GroupHelper
  include TicketHelper
  include WorkspaceHelper

  before(:each) do
    delete_all_business_calendar_except_default
  end

  it_should_behave_like :ConfigurationActions, {module_name: 'TicketBusinessCalendarPolicyConfiguration', _partial_status: false, _dependencies: false, global: true}

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  context 'internal url' do
    it 'should return internal url for dynamic model' do
    @account = Account.current
    Workspace.first.make_current
    bh_name = Faker::Name.name
    bc = create_business_calendar(name: bh_name)
    bc.workspace_id = Workspace.current.display_id
    bc.save

    policy_param = business_calendar_policy_param({ module_type: 'ticket', business_calendar_id: bc.id })
    bhp = create_business_calendar_policy(policy_param)
    instance_config = Account.current.instance_configurations.find_by(entity_api_name: bhp.api_name, module_type: 'TicketBusinessCalendarPolicyConfiguration')
    internal_url = described_class.new.internal_url(instance_config)
    expect(internal_url).to be_eql("/ws/#{bhp.workspace_id}/admin/business_calendars?edit_policy=#{bhp.id}")
    ensure
      bhp.destroy
    end
  end

  context 'BHP validation' do
    it 'should successfully allow valid BHP' do
      @account = Account.current
      Workspace.first.make_current
      bh_name = Faker::Name.name
      bc = create_business_calendar(name: bh_name)
      bc.workspace_id = Workspace.current.display_id
      bc.save

      policy_param = business_calendar_policy_param({ module_type: 'ticket', business_calendar_id: bc.id })
      bhp = create_business_calendar_policy(policy_param)
      model = InstanceManagement::Modules::TicketBusinessCalendarPolicyConfiguration.new
      result = model.safe_send(:validate_business_hour_policy, bhp)
      expect(result).to be_nil
    end

    it 'should throw allow invalid BHP - local' do
      @account = Account.current
      Workspace.first.make_current
      bh_name = Faker::Name.name
      bc = create_business_calendar(name: bh_name)
      bc.workspace_id = Workspace.current.display_id
      bc.save

      policy_param = business_calendar_policy_param({ module_type: 'ticket', business_calendar_id: bc.id })
      bhp = create_business_calendar_policy(policy_param)
      model = InstanceManagement::Modules::TicketBusinessCalendarPolicyConfiguration.new
      allow_any_instance_of(BusinessCalendarPolicyDelegator).to receive(:valid?).and_return(false)
      expect { model.safe_send(:validate_business_hour_policy, bhp) }.to raise_error(InstanceManagement::Exceptions::ImportValidationException)
    end

    it 'should throw allow invalid BHP - global' do
      @account = Account.current
      Workspace.global_workspace.make_current
      bh_name = Faker::Name.name
      bc = create_business_calendar(name: bh_name)
      bc.workspace_id = Workspace.current.display_id
      bc.save

      policy_param = business_calendar_policy_param({ module_type: 'ticket', business_calendar_id: bc.id })
      bhp = create_business_calendar_policy(policy_param)
      model = InstanceManagement::Modules::TicketBusinessCalendarPolicyConfiguration.new
      allow_any_instance_of(BusinessCalendarPolicyDelegator).to receive(:valid?).and_return(false)
      expect { model.safe_send(:validate_business_hour_policy, bhp) }.to raise_error(InstanceManagement::Exceptions::ImportValidationException)
    end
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
    policy_param = business_calendar_policy_param({ module_type: 'ticket', business_calendar_id: bc.id, name: name })
    policy = create_business_calendar_policy(policy_param)
    previous_account.make_current
    policy
  end

  def model_for_api_name(name = nil)
    create_new_bhp(name)
  end

  def model_scoper
    BusinessCalendarPolicy.where(workspace_id: Workspace.current.display_id, module_type: BusinessCalendarPolicy::MODULE_TYPES[:ticket])
  end
end

# frozen_string_literal: true
require_relative('../../../spec_helper')
require_relative '../../../../../../spec/helpers/work_schedule_helper'
RSpec.describe InstanceManagement::Modules::WorkScheduleConfiguration, instance_management: true do
  include BusinessCalendarsHelper
  include WorkScheduleHelper

  before(:each) do
    @account = @source_account
  end

  let(:model) { double('WorkSchedule', id: 123) }

  it 'should return construct_hyperlink' do
    expect(described_class.new.send(:construct_hyperlink, model)).to eql("/a/admin/work-schedules/#{model.id}/edit")
  end

  it 'returns the fallback URL' do
    expect(described_class.new.send(:fallback_url, 123)).to eq('/a/admin/work-schedules')
  end

  it_should_behave_like :ConfigurationActions, {module_name: 'WorkScheduleConfiguration', _partial_status: false, _dependencies: false, global: true}

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  private

  def successful_import_model
    create_new_workschedule
  end

  def new_model_data_from_source
    create_new_workschedule
  end

  def create_new_workschedule(name = nil)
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
    work_schedule_name = name ? name : Faker::Name.name
    previous_account.make_current
    create_work_schedule({name: work_schedule_name, business_calendar_id: bc.id, account_id: @account.id})
  end

  def model_for_api_name(name = nil)
    create_new_workschedule(name)
  end

  def model_scoper
    Account.current.work_schedules
  end

  def expected_keys
    %i[name description is_default business_calendar members workspace_api_name]
  end
end

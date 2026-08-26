# frozen_string_literal: true
require 'spec_helper'

describe Workload::ConstructResourceCalendar do
  setup :activate_authlogic

  before do
    @requester = add_new_user(@account)
  end

  it 'should construct resource calendar', focus: true do
    allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
    change = @account.itil_changes.new(
      FactoryBot.attributes_for(:itil_change,
        requester_id: @agent.id,
        owner_id: @agent.id,
        subject: Faker::Lorem.sentence,
        planned_start_date: Time.zone.now,
        planned_end_date: Time.zone.now + 7.days,
        planned_effort: 100))
    change.save
    resource_calendar_args = {
      entity_id: change.id,
      planned_start_date: change.planned_start_date.to_s,
      planned_end_date: change.planned_end_date.to_s,
      entity_type: 'Itil::Change',
      owner_id: change.owner_id,
      effort: change.planned_effort_in_minutes
    }
    ResourceCalendar.where(entity_id: change.id, entity_type: 'Itil::Change').delete_all
    Workload::ConstructResourceCalendar.new.perform(resource_calendar_args)
    days = Date.parse(change.planned_start_date.to_s).business_dates_until(Date.parse(change.planned_end_date.to_s), true)
    resource_calendar = ResourceCalendar.where(entity_id: change.id, entity_type: 'Itil::Change')
    expect(resource_calendar.present?).to be(true)
    expect(resource_calendar.count).to be(days.count)
    allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(false)
  end
end
